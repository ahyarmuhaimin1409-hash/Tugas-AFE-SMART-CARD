`timescale 1ns/1ps
module afe_demo_core #(parameter int FDT_ADVANCE = 0) (input wire clk, rst_n, afe_rx_in, output wire afe_tx_out, afe_tx_en, irq, output wire [3:0] led);
    wire [15:0] xdata_addr;
    wire xdata_wr, xdata_rd;
    wire [7:0] xdata_wdata, xdata_rdata;
    fpga_fsm_host host(.hw_id_ok(led[0]), .rx_seen(led[1]), .crc_ok(led[2]), .tx_seen(led[3]), .*);
    picc_coproc_top #(.FDT_ADVANCE(FDT_ADVANCE)) picc(.*);
endmodule
