// =============================================================================
// Module      : picc_coproc_top
// Role        : R4 - Top-Level ISO/IEC 14443 Type-A Coprocessor (R1+R2+R3+R4)
// Description : Integrates rx_decoder (R1), tx_encoder (R2), RX/TX fifo_sync
//               + standalone crc_a (R3), and fdt_timer + coproc_bridge (R4).
//               Exposes the exact 16-bit 8051 XDATA/MOVX slave interface
//               (0x8000..0x800F, HW_ID = 0xA1) frozen in Firmware_F2/coproc_regs.h.
// =============================================================================
`timescale 1ns/1ps

module picc_coproc_top #(
    parameter logic [15:0] BASE_ADDR = 16'h8000,
    parameter int FDT_ADVANCE = 0
) (
    input  logic        clk,          // 13.56 MHz (Fc)
    input  logic        rst_n,        // Active-low reset

    // Analog Front-End (AFE) boundary
    input  logic        afe_rx_in,
    output logic        afe_tx_out,
    output logic        afe_tx_en,

    // 8051 XDATA / MOVX peripheral bus (0x8000..0x800F)
    input  logic [15:0] xdata_addr,
    input  logic        xdata_wr,
    input  logic        xdata_rd,
    input  logic [7:0]  xdata_wdata,
    output logic [7:0]  xdata_rdata,
    output logic        irq
);

    // Control & command wires from coproc_bridge
    logic       rx_en;
    logic       tx_en;
    logic       tx_crc_append;
    logic       rx_crc_en;
    logic       fdt_bypass;
    logic       short_frame_en;
    logic       tx_arm;
    logic       tx_abort_strobe;
    logic       rx_fifo_flush;
    logic       tx_fifo_flush;
    logic       crc_clr_strobe;
    logic       soft_reset_strobe;

    // RX FIFO wires
    logic       rx_fifo_wr_en;
    logic [7:0] rx_fifo_wdata;
    logic       rx_fifo_rd_en;
    logic [7:0] rx_fifo_rdata;
    logic       rx_fifo_full;
    logic       rx_fifo_empty;
    logic [5:0] rx_fifo_count;
    logic       rx_fifo_ovf_pulse;

    // TX FIFO wires
    logic       tx_fifo_wr_en;
    logic [7:0] tx_fifo_wdata;
    logic       tx_fifo_rd_en;
    logic [7:0] tx_fifo_rdata;
    logic       tx_fifo_full;
    logic       tx_fifo_empty;
    logic [5:0] tx_fifo_count;

    // Standalone R3 CRC-A wires
    logic       crc_byte_valid;
    logic [7:0] crc_byte_in;
    logic [7:0] crc_low;
    logic [7:0] crc_high;

    // RX status & FDT wires
    logic       rx_active;
    logic       rx_done_pulse;
    logic       rx_eof_pulse;
    logic       rx_parity_err_pulse;
    logic       rx_crc_err_pulse;
    logic       last_rx_bit;
    logic       rx_is_short;
    logic [3:0] rx_last_bits;

    // TX status wires
    logic       tx_active;
    logic       tx_done_pulse;
    logic       tx_underflow;
    logic [5:0] tx_frame_len;

    // FDT wires
    logic       fdt_armed;
    logic       fdt_permit;
    logic       fdt_expired;
    logic       fdt_late_err_pulse;

    // R1: Modified Miller RX Decoder
    rx_decoder u_r1_rx (
        .clk              (clk),
        .rst_n            (rst_n),
        .soft_reset       (soft_reset_strobe),
        .rx_en            (rx_en && !tx_active), // Half-duplex: mute RX during own TX
        .short_frame_en   (short_frame_en),
        .rx_crc_en        (rx_crc_en),
        .afe_rx_in        (afe_rx_in),
        .fifo_wr_en       (rx_fifo_wr_en),
        .fifo_wdata       (rx_fifo_wdata),
        .rx_active        (rx_active),
        .rx_done_pulse    (rx_done_pulse),
        .rx_eof_pulse     (rx_eof_pulse),
        .parity_err_pulse (rx_parity_err_pulse),
        .crc_err_pulse    (rx_crc_err_pulse),
        .last_rx_bit      (last_rx_bit),
        .rx_is_short      (rx_is_short),
        .rx_last_bits     (rx_last_bits)
    );

    // R3: RX FIFO (8x32)
    fifo_sync #(.WIDTH(8), .DEPTH(32)) u_r3_rx_fifo (
        .clk       (clk),
        .rst_n     (rst_n),
        .flush     (rx_fifo_flush),
        .wr_en     (rx_fifo_wr_en),
        .rd_en     (rx_fifo_rd_en),
        .din       (rx_fifo_wdata),
        .dout      (rx_fifo_rdata),
        .full      (rx_fifo_full),
        .empty     (rx_fifo_empty),
        .count     (rx_fifo_count),
        .ovf_pulse (rx_fifo_ovf_pulse),
        .udf_pulse ()
    );

    // R3: TX FIFO (8x32)
    fifo_sync #(.WIDTH(8), .DEPTH(32)) u_r3_tx_fifo (
        .clk       (clk),
        .rst_n     (rst_n),
        .flush     (tx_fifo_flush),
        .wr_en     (tx_fifo_wr_en),
        .rd_en     (tx_fifo_rd_en),
        .din       (tx_fifo_wdata),
        .dout      (tx_fifo_rdata),
        .full      (tx_fifo_full),
        .empty     (tx_fifo_empty),
        .count     (tx_fifo_count),
        .ovf_pulse (),
        .udf_pulse ()
    );

    // R3: Standalone ISO/IEC 14443-3 CRC-A Engine (0x800C..0x800E)
    crc_a u_r3_crc (
        .clk        (clk),
        .rst_n      (rst_n),
        .clr        (crc_clr_strobe),
        .byte_valid (crc_byte_valid),
        .byte_in    (crc_byte_in),
        .crc_out    (),
        .crc_low    (crc_low),
        .crc_high   (crc_high)
    );

    // R2: Teammate TX Encoder (via synthesizable coproc_regs.h + CRC-A adapter)
    tx_r2_wrapper u_r2_tx (
        .clk           (clk),
        .rst_n         (rst_n),
        .soft_reset    (soft_reset_strobe),
        .tx_en         (tx_en),
        .tx_arm        (tx_arm),
        .fdt_permit    (fdt_permit),
        .fdt_bypass    (fdt_bypass),
        .fdt_late_err  (fdt_late_err_pulse),
        .tx_abort      (tx_abort_strobe),
        .tx_crc_append (tx_crc_append),
        .tx_frame_len  (tx_frame_len),
        .fifo_empty    (tx_fifo_empty),
        .fifo_count    (tx_fifo_count),
        .fifo_rdata    (tx_fifo_rdata),
        .fifo_rd_en    (tx_fifo_rd_en),
        .afe_tx_out    (afe_tx_out),
        .afe_tx_en     (afe_tx_en),
        .tx_active     (tx_active),
        .tx_done_pulse (tx_done_pulse),
        .tx_underflow  (tx_underflow)
    );

    // R4: Frame Delay Time (FDT) Generator
    fdt_timer #(.FDT_BIT0_CYCLES(1172-FDT_ADVANCE), .FDT_BIT1_CYCLES(1236-FDT_ADVANCE)) u_r4_fdt (
        .clk                (clk),
        .rst_n              (rst_n),
        .soft_reset         (soft_reset_strobe),
        .afe_rx_in          (afe_rx_in),
        .rx_eof_pulse       (rx_eof_pulse),
        .last_rx_bit        (last_rx_bit),
        .tx_arm             (tx_arm),
        .tx_active          (tx_active),
        .fdt_bypass         (fdt_bypass),
        .fdt_armed          (fdt_armed),
        .fdt_permit         (fdt_permit),
        .fdt_expired        (fdt_expired),
        .fdt_late_err_pulse (fdt_late_err_pulse),
        .rx_eof_seen        ()
    );

    // R4: 8051 XDATA/MOVX Bridge (Frozen Firmware coproc_regs.h 0x8000..0x800F)
    coproc_bridge #(
        .BASE_ADDR (BASE_ADDR)
    ) u_r4_bridge (
        .clk                 (clk),
        .rst_n               (rst_n),
        .xdata_addr          (xdata_addr),
        .xdata_wr            (xdata_wr),
        .xdata_rd            (xdata_rd),
        .xdata_wdata         (xdata_wdata),
        .xdata_rdata         (xdata_rdata),
        .irq                 (irq),
        .rx_en               (rx_en),
        .tx_en               (tx_en),
        .tx_crc_append       (tx_crc_append),
        .rx_crc_en           (rx_crc_en),
        .fdt_bypass          (fdt_bypass),
        .short_frame_en      (short_frame_en),
        .tx_arm              (tx_arm),
        .tx_abort_strobe     (tx_abort_strobe),
        .rx_fifo_flush       (rx_fifo_flush),
        .tx_fifo_flush       (tx_fifo_flush),
        .crc_clr_strobe      (crc_clr_strobe),
        .soft_reset_strobe   (soft_reset_strobe),
        .tx_frame_len        (tx_frame_len),
        .rx_fifo_rdata       (rx_fifo_rdata),
        .rx_fifo_count       (rx_fifo_count),
        .rx_fifo_empty       (rx_fifo_empty),
        .rx_fifo_full        (rx_fifo_full),
        .rx_fifo_rd_en       (rx_fifo_rd_en),
        .rx_is_short         (rx_is_short),
        .rx_last_bits        (rx_last_bits),
        .tx_fifo_wr_en       (tx_fifo_wr_en),
        .tx_fifo_wdata       (tx_fifo_wdata),
        .tx_fifo_count       (tx_fifo_count),
        .tx_fifo_empty       (tx_fifo_empty),
        .tx_fifo_full        (tx_fifo_full),
        .crc_byte_valid      (crc_byte_valid),
        .crc_byte_in         (crc_byte_in),
        .crc_low             (crc_low),
        .crc_high            (crc_high),
        .rx_done_pulse       (rx_done_pulse),
        .tx_done_pulse       (tx_done_pulse),
        .rx_parity_err_pulse (rx_parity_err_pulse),
        .rx_crc_err_pulse    (rx_crc_err_pulse),
        .rx_fifo_ovf_pulse   (rx_fifo_ovf_pulse),
        .fdt_late_err_pulse  (fdt_late_err_pulse),
        .rx_active           (rx_active),
        .tx_active           (tx_active),
        .fdt_armed           (fdt_armed),
        .fdt_permit          (fdt_permit),
        .last_rx_bit         (last_rx_bit),
        .fdt_expired         (fdt_expired)
    );

endmodule
