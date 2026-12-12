// =============================================================================
// Module      : rx_decoder
// Role        : R1 - ISO/IEC 14443 Type-A Modified Miller RX Decoder
// Description : 2-FF input synchronizer, SoF/EoF detector, 106 kbps bit timer
//               (128 cycles @ 13.56 MHz), 3-sample majority voting in first/second
//               half-bit windows, LSB-first byte packer, odd parity checker,
//               7-bit short-frame gate (CTRL.SHORT_FRAME_EN), optional hardware
//               RX CRC-A residue check (CTRL.RX_CRC_EN), and synchronous soft reset.
// =============================================================================
`timescale 1ns/1ps

module rx_decoder #(
    parameter int BIT_CYCLES  = 128,
    // Sample points inside 27..41 cycle (2..3 us) pause windows
    parameter int H1_S0       = 14,
    parameter int H1_S1       = 18,
    parameter int H1_S2       = 22,
    parameter int H2_S0       = 78,
    parameter int H2_S1       = 82,
    parameter int H2_S2       = 86
) (
    input  logic       clk,
    input  logic       rst_n,
    input  logic       soft_reset,
    input  logic       rx_en,
    input  logic       short_frame_en,
    input  logic       rx_crc_en,
    input  logic       afe_rx_in,

    // RX FIFO interface
    output logic       fifo_wr_en,
    output logic [7:0] fifo_wdata,

    // Status & FDT interface
    output logic       rx_active,
    output logic       rx_done_pulse,
    output logic       rx_eof_pulse,
    output logic       parity_err_pulse,
    output logic       crc_err_pulse,
    output logic       last_rx_bit,
    output logic       rx_is_short,
    output logic [3:0] rx_last_bits
);

    localparam logic [15:0] CRC_A_INIT = 16'h6363;
    localparam logic [15:0] CRC_A_POLY = 16'h8408;

    typedef enum logic [2:0] {
        ST_IDLE,
        ST_SOF_WAIT,
        ST_BIT_RUN,
        ST_DONE
    } rx_state_t;

    rx_state_t state;

    // 2-FF synchronizer + edge detect
    logic rx_sync1, rx_sync2, rx_prev;
    logic rx_falling;

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            rx_sync1 <= 1'b1;
            rx_sync2 <= 1'b1;
            rx_prev  <= 1'b1;
        end else begin
            rx_sync1 <= afe_rx_in;
            rx_sync2 <= rx_sync1;
            rx_prev  <= rx_sync2;
        end
    end

    assign rx_falling = (rx_prev == 1'b1) && (rx_sync2 == 1'b0);

    // Bit-period counter & sampling registers
    logic [6:0] bit_cnt_cyc;   // 0..127
    logic [2:0] h1_samples;
    logic [2:0] h2_samples;
    logic       h1_low;        // Majority vote: pause in first half (Seq Z)
    logic       h2_low;        // Majority vote: pause in second half (Seq X)

    // 3-bit majority detector (Fig. 11 in IEEE paper): active-low pause means >=2 zeros
    function automatic logic maj3_low(input logic [2:0] s);
        logic maj_one;
        maj_one = (s[0] & s[1]) | (s[0] & s[2]) | (s[1] & s[2]);
        return ~maj_one;
    endfunction

    // ISO/IEC 14443-3 Type-A CRC-16 step (LSB-first, poly 0x8408, residue == 0x0000)
    function automatic logic [15:0] crc16_a_step(input logic [15:0] crc_in, input logic [7:0] din);
        logic [15:0] c;
        c = crc_in ^ {8'h00, din};
        for (int i = 0; i < 8; i++) begin
            if (c[0]) c = (c >> 1) ^ CRC_A_POLY;
            else      c = (c >> 1);
        end
        return c;
    endfunction

    assign h1_low = maj3_low(h1_samples);
    assign h2_low = maj3_low(h2_samples);

    // Frame/byte assembly & internal RX CRC-A residue tracker
    logic [7:0]  shift_reg;
    logic [3:0]  bit_idx;       // 0..7 = data, 8 = parity
    logic [5:0]  byte_cnt;
    logic        prev_bit;
    logic        cur_last_bit;
    logic [15:0] rx_crc_reg;

    assign rx_active = (state == ST_SOF_WAIT) || (state == ST_BIT_RUN);

    always_ff @(posedge clk) begin
        if (!rst_n || soft_reset) begin
            state            <= ST_IDLE;
            bit_cnt_cyc      <= '0;
            h1_samples       <= 3'b111;
            h2_samples       <= 3'b111;
            shift_reg        <= 8'h00;
            bit_idx          <= 4'd0;
            byte_cnt         <= 6'd0;
            prev_bit         <= 1'b0;
            cur_last_bit     <= 1'b0;
            rx_crc_reg       <= CRC_A_INIT;
            fifo_wr_en       <= 1'b0;
            fifo_wdata       <= 8'h00;
            rx_done_pulse    <= 1'b0;
            rx_eof_pulse     <= 1'b0;
            parity_err_pulse <= 1'b0;
            crc_err_pulse    <= 1'b0;
            last_rx_bit      <= 1'b0;
            rx_is_short      <= 1'b0;
            rx_last_bits     <= 4'd0;
        end else begin
            // Default 1-cycle pulses
            fifo_wr_en       <= 1'b0;
            rx_done_pulse    <= 1'b0;
            rx_eof_pulse     <= 1'b0;
            parity_err_pulse <= 1'b0;
            crc_err_pulse    <= 1'b0;

            case (state)
                ST_IDLE: begin
                    bit_cnt_cyc <= 7'd0;
                    bit_idx     <= 4'd0;
                    byte_cnt    <= 6'd0;
                    shift_reg   <= 8'h00;
                    prev_bit    <= 1'b0;
                    rx_crc_reg  <= CRC_A_INIT;
                    if (rx_en && rx_falling) begin
                        state       <= ST_SOF_WAIT;
                        bit_cnt_cyc <= 7'd1;
                    end
                end

                ST_SOF_WAIT: begin
                    // Wait remainder of SoF (Sequence Z) bit period
                    if (bit_cnt_cyc == 7'(BIT_CYCLES - 1)) begin
                        state       <= ST_BIT_RUN;
                        bit_cnt_cyc <= 7'd0;
                        h1_samples  <= 3'b111;
                        h2_samples  <= 3'b111;
                    end else begin
                        bit_cnt_cyc <= bit_cnt_cyc + 1'b1;
                    end
                end

                ST_BIT_RUN: begin
                    // Capture 3 samples in first half and 3 in second half
                    if (bit_cnt_cyc == 7'(H1_S0)) h1_samples[0] <= rx_sync2;
                    if (bit_cnt_cyc == 7'(H1_S1)) h1_samples[1] <= rx_sync2;
                    if (bit_cnt_cyc == 7'(H1_S2)) h1_samples[2] <= rx_sync2;

                    if (bit_cnt_cyc == 7'(H2_S0)) h2_samples[0] <= rx_sync2;
                    if (bit_cnt_cyc == 7'(H2_S1)) h2_samples[1] <= rx_sync2;
                    if (bit_cnt_cyc == 7'(H2_S2)) h2_samples[2] <= rx_sync2;

                    // End of bit period -> decode symbol
                    if (bit_cnt_cyc == 7'(BIT_CYCLES - 1)) begin
                        bit_cnt_cyc <= 7'd0;
                        h1_samples  <= 3'b111;
                        h2_samples  <= 3'b111;

                        if (h2_low) begin
                            // Sequence X -> bit '1'
                            prev_bit     <= 1'b1;
                            cur_last_bit <= 1'b1;
                            if (bit_idx < 4'd8) begin
                                shift_reg <= {1'b1, shift_reg[7:1]}; // LSB-first
                                bit_idx   <= bit_idx + 1'b1;
                            end else begin
                                // 9th bit = Odd parity
                                if ((^shift_reg ^ 1'b1) != 1'b1) begin
                                    parity_err_pulse <= 1'b1;
                                end
                                fifo_wr_en <= 1'b1;
                                fifo_wdata <= shift_reg;
                                rx_crc_reg <= crc16_a_step(rx_crc_reg, shift_reg);
                                bit_idx    <= 4'd0;
                                byte_cnt   <= byte_cnt + 1'b1;
                            end
                        end else if (h1_low || prev_bit) begin
                            // Sequence Z (h1_low) OR Sequence Y after '1' (prev_bit==1) -> bit '0'
                            prev_bit     <= 1'b0;
                            cur_last_bit <= 1'b0;
                            if (bit_idx < 4'd8) begin
                                shift_reg <= {1'b0, shift_reg[7:1]}; // LSB-first
                                bit_idx   <= bit_idx + 1'b1;
                            end else begin
                                // 9th bit = Odd parity
                                if ((^shift_reg ^ 1'b0) != 1'b1) begin
                                    parity_err_pulse <= 1'b1;
                                end
                                fifo_wr_en <= 1'b1;
                                fifo_wdata <= shift_reg;
                                rx_crc_reg <= crc16_a_step(rx_crc_reg, shift_reg);
                                bit_idx    <= 4'd0;
                                byte_cnt   <= byte_cnt + 1'b1;
                            end
                        end else begin
                            // Sequence Y after '0' (h1_low==0, h2_low==0, prev_bit==0) -> EoF
                            if (byte_cnt == 6'd0 && bit_idx == 4'd7) begin
                                if (short_frame_en) begin
                                    // 7-bit Short Frame (e.g., REQA = 0x26, WUPA = 0x52)
                                    fifo_wr_en   <= 1'b1;
                                    fifo_wdata   <= {1'b0, shift_reg[7:1]};
                                    rx_is_short  <= 1'b1;
                                    rx_last_bits <= 4'd7;
                                    last_rx_bit  <= cur_last_bit;
                                    rx_eof_pulse <= 1'b1;
                                    state        <= ST_DONE;
                                end else begin
                                    // Short frames disabled by CTRL.SHORT_FRAME_EN=0
                                    state <= ST_IDLE;
                                end
                            end else begin
                                rx_is_short  <= 1'b0;
                                rx_last_bits <= (bit_idx == 4'd0) ? 4'd8 : bit_idx;
                                last_rx_bit  <= cur_last_bit;
                                rx_eof_pulse <= 1'b1;
                                // Optional HW CRC-A residue check on >=3-byte standard frames
                                if (rx_crc_en && (byte_cnt >= 6'd3) && (rx_crc_reg != 16'h0000)) begin
                                    crc_err_pulse <= 1'b1;
                                end
                                state        <= ST_DONE;
                            end
                        end
                    end else begin
                        bit_cnt_cyc <= bit_cnt_cyc + 1'b1;
                    end
                end

                ST_DONE: begin
                    rx_done_pulse <= 1'b1;
                    state         <= ST_IDLE;
                end

                default: state <= ST_IDLE;
            endcase
        end
    end

endmodule
