// =============================================================================
// Module      : fdt_timer
// Role        : R4 - ISO/IEC 14443-3 Frame Delay Time (FDT) Generator
// Description : Counts Fc cycles from the synchronized return HIGH at the end of
//               the last PCD pause. Analog and downstream delays are additional.
//               Target = 1172 cycles if last_rx_bit == 0,
//                        1236 cycles if last_rx_bit == 1.
//               Exposes FDT_STATUS bits matching Firmware coproc_regs.h:
//                 [0] fdt_armed   (counting after RX EoF)
//                 [1] fdt_permit  (window open)
//                 [2] last_rx_bit (0=1172, 1=1236)
//                 [3] fdt_expired (late deadline missed)
// =============================================================================
`timescale 1ns/1ps

module fdt_timer #(
    parameter int FDT_BIT0_CYCLES = 1172,
    parameter int FDT_BIT1_CYCLES = 1236,
    parameter int FDT_WINDOW      = 16    // Cycles after target before late error
) (
    input  logic clk,
    input  logic rst_n,
    input  logic soft_reset,
    input  logic afe_rx_in,
    input  logic rx_eof_pulse,
    input  logic last_rx_bit,
    input  logic tx_arm,
    input  logic tx_active,
    input  logic fdt_bypass,

    output logic fdt_armed,
    output logic fdt_permit,
    output logic fdt_expired,
    output logic fdt_late_err_pulse,
    output logic rx_eof_seen
);

    typedef enum logic [2:0] {
        FDT_IDLE,
        FDT_PAUSE_LOW,
        FDT_COUNT_HIGH,
        FDT_PERMIT_WIN,
        FDT_EXPIRED_ST
    } fdt_state_t;

    fdt_state_t state;

    // 2-FF synchronizer for afe_rx_in
    logic rx_s1, rx_s2, rx_prev;
    logic rx_falling;

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            rx_s1   <= 1'b1;
            rx_s2   <= 1'b1;
            rx_prev <= 1'b1;
        end else begin
            rx_s1   <= afe_rx_in;
            rx_s2   <= rx_s1;
            rx_prev <= rx_s2;
        end
    end

    assign rx_falling = (rx_prev == 1'b1) && (rx_s2 == 1'b0);

    logic [11:0] fdt_cnt;
    logic [11:0] target_cycles;
    logic        eof_latched;

    assign target_cycles = last_rx_bit ? 12'(FDT_BIT1_CYCLES) : 12'(FDT_BIT0_CYCLES);
    assign fdt_armed     = eof_latched && ((state == FDT_PAUSE_LOW) || (state == FDT_COUNT_HIGH));
    assign fdt_permit    = (state == FDT_PERMIT_WIN);
    assign fdt_expired   = (state == FDT_EXPIRED_ST);
    assign rx_eof_seen   = eof_latched;

    always_ff @(posedge clk) begin
        if (!rst_n || soft_reset) begin
            state              <= FDT_IDLE;
            fdt_cnt            <= 12'd0;
            eof_latched        <= 1'b0;
            fdt_late_err_pulse <= 1'b0;
        end else begin
            fdt_late_err_pulse <= 1'b0;

            if (rx_eof_pulse) begin
                eof_latched <= 1'b1;
            end

            // Invalidate the preceding reference when another pause begins.
            if (rx_falling && !tx_active) begin
                state       <= FDT_PAUSE_LOW;
                fdt_cnt     <= 12'd0;
                eof_latched <= 1'b0;
            end else begin
                case (state)
                    FDT_IDLE: begin
                        fdt_cnt <= 12'd0;
                    end

                    FDT_PAUSE_LOW: begin
                        fdt_cnt <= 12'd0;
                        if (rx_s2 == 1'b1) begin
                            fdt_cnt <= 12'd1;
                            state <= FDT_COUNT_HIGH;
                        end
                    end

                    FDT_COUNT_HIGH: begin
                        fdt_cnt <= fdt_cnt + 1'b1;
                        if (eof_latched && (fdt_cnt >= (target_cycles - 12'd1))) begin
                            state <= FDT_PERMIT_WIN;
                        end
                    end

                    FDT_PERMIT_WIN: begin
                        fdt_cnt <= fdt_cnt + 1'b1;
                        if (tx_active) begin
                            // TX successfully launched inside FDT window
                            state       <= FDT_IDLE;
                            eof_latched <= 1'b0;
                        end else if (fdt_cnt >= (target_cycles + 12'(FDT_WINDOW))) begin
                            state <= FDT_EXPIRED_ST;
                            if (tx_arm && !fdt_bypass) begin
                                fdt_late_err_pulse <= 1'b1;
                            end
                        end
                    end

                    FDT_EXPIRED_ST: begin
                        if (tx_active) begin
                            // Cleared if transmitted via FDT_BYPASS
                            eof_latched <= 1'b0;
                            state       <= FDT_IDLE;
                        end else if (tx_arm && !fdt_bypass) begin
                            fdt_late_err_pulse <= 1'b1;
                            eof_latched        <= 1'b0;
                            state              <= FDT_IDLE;
                        end
                    end

                    default: state <= FDT_IDLE;
                endcase
            end
        end
    end

endmodule
