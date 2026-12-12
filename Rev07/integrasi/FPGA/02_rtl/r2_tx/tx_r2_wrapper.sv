// =============================================================================
// Module      : tx_r2_wrapper
// Role        : R2 - Synthesizable Adapter for Teammate's tx_encoder (YEKVO R2-D2)
// Description : Wraps unmodified teammate tx_encoder.sv (1-cycle prefetch,
//               tx_byte_len, fdt_ready, tx_mod/tx_active) and provides full
//               compliance with Firmware F2 coproc_regs.h & picc_coproc_top:
//                 1. FWFT -> 1-cycle synchronous FIFO prefetch buffer (tx_dout_reg)
//                 2. On-the-fly TX CRC-A auto-append (CTRL.TX_CRC_EN = 1)
//                 3. CTRL.TX_EN fail-safe gate & FDT_BYPASS / FDT_LATE /
//                    TX_ABORT / SOFT_RESET clean recovery
// =============================================================================
`timescale 1ns/1ps

module tx_r2_wrapper #(
    parameter int BIT_CYCLES = 128,
    parameter int SUB_DIV    = 16
) (
    input  logic       clk,
    input  logic       rst_n,
    input  logic       soft_reset,

    // Control & FDT gate (coproc_bridge 0x8000..0x800F contract)
    input  logic       tx_en,           // CTRL[1]: master fail-safe load-mod gate
    input  logic       tx_arm,          // CMD[0] latched arm waiting for FDT
    input  logic       fdt_permit,      // From R4 FDT timer
    input  logic       fdt_bypass,      // CTRL[4]: 1 = bypass FDT gate
    input  logic       fdt_late_err,    // From R4 FDT timer: abort if FDT expired
    input  logic       tx_abort,        // CMD[1]: immediate abort strobe
    input  logic       tx_crc_append,   // CTRL[2]: append TX CRC-A after payload
    input  logic [5:0] tx_frame_len,    // TX_FRAME_CFG[5:0] (0 -> fallback to fifo_count)

    // TX FIFO interface (FWFT fifo_sync)
    input  logic       fifo_empty,
    input  logic [5:0] fifo_count,
    input  logic [7:0] fifo_rdata,
    output logic       fifo_rd_en,

    // AFE Uplink interface
    output logic       afe_tx_out,
    output logic       afe_tx_en,

    // Status
    output logic       tx_active,
    output logic       tx_done_pulse,
    output logic       tx_underflow
);

    localparam logic [15:0] CRC_A_INIT = 16'h6363;
    localparam logic [15:0] CRC_A_POLY = 16'h8408;

    function automatic logic [15:0] crc16_a_step(input logic [15:0] crc_in, input logic [7:0] din);
        logic [15:0] c;
        c = crc_in ^ {8'h00, din};
        for (int i = 0; i < 8; i++) begin
            if (c[0]) c = (c >> 1) ^ CRC_A_POLY;
            else      c = (c >> 1);
        end
        return c;
    endfunction

    typedef enum logic {
        W_IDLE   = 1'b0,
        W_ACTIVE = 1'b1
    } wrap_state_t;

    wrap_state_t wrap_state;
    logic [5:0]  rem_payload;
    logic        crc_append_lat;
    logic [1:0]  crc_phase;      // 0=payload, 1=CRC_LO, 2=CRC_HI, 3=done
    logic [15:0] crc_reg;
    logic [7:0]  tx_dout_reg;

    // Effective payload & total length sent to teammate's tx_encoder
    logic [5:0] eff_payload_len;
    logic [5:0] enc_byte_len_comb;
    logic       abort_any;
    logic       enc_tx_arm;
    logic       enc_fifo_empty;
    logic       enc_fifo_rd_en;
    logic       core_tx_mod;
    logic       core_tx_active;
    logic       core_tx_done;
    logic       core_tx_underflow;

    assign eff_payload_len   = (tx_frame_len != 6'd0) ? tx_frame_len : fifo_count;
    assign enc_byte_len_comb = tx_crc_append ? (eff_payload_len + 6'd2) : eff_payload_len;
    assign abort_any         = tx_abort || fdt_late_err || soft_reset;

    // Arm core once per transaction on W_IDLE when TX_EN=1, TX_ARM=1, and FIFO non-empty
    assign enc_tx_arm = (wrap_state == W_IDLE) && tx_en && tx_arm && !fifo_empty && !abort_any;

    // Multiplex payload vs on-the-fly TX CRC-A bytes for core's 1-cycle prefetch
    always_comb begin
        fifo_rd_en     = 1'b0;
        enc_fifo_empty = 1'b1;

        if (wrap_state == W_ACTIVE) begin
            if (rem_payload != 6'd0) begin
                enc_fifo_empty = fifo_empty;
                fifo_rd_en     = enc_fifo_rd_en;
            end else if ((crc_phase == 2'd1) || (crc_phase == 2'd2)) begin
                enc_fifo_empty = 1'b0;
                fifo_rd_en     = 1'b0;
            end
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wrap_state     <= W_IDLE;
            rem_payload    <= 6'd0;
            crc_append_lat <= 1'b0;
            crc_phase      <= 2'd0;
            crc_reg        <= CRC_A_INIT;
            tx_dout_reg    <= 8'h00;
        end else if (abort_any) begin
            wrap_state     <= W_IDLE;
            rem_payload    <= 6'd0;
            crc_append_lat <= 1'b0;
            crc_phase      <= 2'd0;
            crc_reg        <= CRC_A_INIT;
            tx_dout_reg    <= 8'h00;
        end else begin
            case (wrap_state)
                W_IDLE: begin
                    if (enc_tx_arm) begin
                        wrap_state     <= W_ACTIVE;
                        rem_payload    <= eff_payload_len;
                        crc_append_lat <= tx_crc_append;
                        crc_phase      <= 2'd0;
                        crc_reg        <= CRC_A_INIT;
                    end
                end

                W_ACTIVE: begin
                    if (core_tx_done || core_tx_underflow) begin
                        wrap_state     <= W_IDLE;
                        rem_payload    <= 6'd0;
                        crc_append_lat <= 1'b0;
                        crc_phase      <= 2'd0;
                    end else if (enc_fifo_rd_en) begin
                        if (rem_payload != 6'd0) begin
                            tx_dout_reg <= fifo_rdata;
                            crc_reg     <= crc16_a_step(crc_reg, fifo_rdata);
                            rem_payload <= rem_payload - 6'd1;
                            if ((rem_payload == 6'd1) && crc_append_lat) begin
                                crc_phase <= 2'd1;
                            end
                        end else if (crc_phase == 2'd1) begin
                            tx_dout_reg <= crc_reg[7:0];
                            crc_phase   <= 2'd2;
                        end else if (crc_phase == 2'd2) begin
                            tx_dout_reg <= crc_reg[15:8];
                            crc_phase   <= 2'd3;
                        end
                    end
                end

                default: wrap_state <= W_IDLE;
            endcase
        end
    end

    // Teammate's unmodified R2 TX encoder module (YEKVO R2-D2)
    tx_encoder #(
        .SUBCARRIER_DIV    (SUB_DIV),
        .BIT_CYCLES        (BIT_CYCLES),
        .LEN_WIDTH         (6),
        .FAULT_EARLY_START (1'b0)
    ) u_tx_core (
        .clk          (clk),
        .rst_n        (rst_n),
        .tx_arm       (enc_tx_arm),
        .tx_abort     (abort_any),
        .fdt_ready    (fdt_permit || fdt_bypass),
        .tx_byte_len  (enc_byte_len_comb),
        .fifo_dout    (tx_dout_reg),
        .fifo_empty   (enc_fifo_empty),
        .fifo_rd_en   (enc_fifo_rd_en),
        .tx_mod       (core_tx_mod),
        .tx_active    (core_tx_active),
        .tx_done      (core_tx_done),
        .tx_underflow (core_tx_underflow)
    );

    // Master fail-safe AFE load modulator gating
    assign afe_tx_en     = tx_en && core_tx_active && !abort_any;
    assign afe_tx_out    = afe_tx_en ? core_tx_mod : 1'b0;
    assign tx_active     = core_tx_active;
    assign tx_done_pulse = core_tx_done;
    assign tx_underflow  = core_tx_underflow;

endmodule
