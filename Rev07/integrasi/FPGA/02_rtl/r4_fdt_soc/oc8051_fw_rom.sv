// =============================================================================
// Module      : oc8051_fw_rom
// Role        : Synthesizable 8 KB 4-Bank BRAM Instruction ROM for OC8051
// Description : Serves unaligned 32-bit instruction words
//               {rom[addr+3], rom[addr+2], rom[addr+1], rom[addr]} in 1 clock
//               cycle (0 wait-state Wishbone) using 4 byte-interleaved 2048x8
//               synchronous ROM banks initialized via $readmemh from
//               fw_picc_lane0..3.mem (generated from Firmware fw_picc_full.mem).
// =============================================================================
`timescale 1ns/1ps

module oc8051_fw_rom #(
    parameter string LANE0_FILE = "fw_picc_lane0.mem",
    parameter string LANE1_FILE = "fw_picc_lane1.mem",
    parameter string LANE2_FILE = "fw_picc_lane2.mem",
    parameter string LANE3_FILE = "fw_picc_lane3.mem"
) (
    input  logic        clk,
    input  logic        rst,        // Active-high reset (OC8051 Wishbone convention)
    input  logic [15:0] wbi_adr_i,
    input  logic        wbi_stb_i,
    output logic [31:0] wbi_dat_o,
    output logic        wbi_ack_o
);

    // 4 x 2048 x 8 = 8192 bytes (8 KB CODE ROM; fw_picc_full is 4619 bytes)
    (* rom_style = "block" *) logic [7:0] rom_b0 [0:2047];
    (* rom_style = "block" *) logic [7:0] rom_b1 [0:2047];
    (* rom_style = "block" *) logic [7:0] rom_b2 [0:2047];
    (* rom_style = "block" *) logic [7:0] rom_b3 [0:2047];

    initial begin
        $readmemh(LANE0_FILE, rom_b0);
        $readmemh(LANE1_FILE, rom_b1);
        $readmemh(LANE2_FILE, rom_b2);
        $readmemh(LANE3_FILE, rom_b3);
    end

    logic [10:0] word_addr;
    logic [1:0]  byte_off;
    logic [10:0] a0, a1, a2, a3;

    assign word_addr = wbi_adr_i[12:2];
    assign byte_off  = wbi_adr_i[1:0];

    // Wrap-safe next-word addressing for unaligned 4-byte fetch
    assign a0 = (byte_off > 2'd0) ? (word_addr + 11'd1) : word_addr;
    assign a1 = (byte_off > 2'd1) ? (word_addr + 11'd1) : word_addr;
    assign a2 = (byte_off > 2'd2) ? (word_addr + 11'd1) : word_addr;
    assign a3 = word_addr;

    logic [7:0] q0, q1, q2, q3;
    logic [1:0] byte_off_r;

    always_ff @(posedge clk) begin
        q0 <= rom_b0[a0];
        q1 <= rom_b1[a1];
        q2 <= rom_b2[a2];
        q3 <= rom_b3[a3];
    end

    always_ff @(posedge clk) begin
        if (rst) begin
            byte_off_r <= 2'd0;
            wbi_ack_o  <= 1'b0;
        end else begin
            byte_off_r <= byte_off;
            wbi_ack_o  <= wbi_stb_i;
        end
    end

    // Rotate 4 lanes so wbi_dat_o = {rom[addr+3], rom[addr+2], rom[addr+1], rom[addr]}
    always_comb begin
        case (byte_off_r)
            2'd0:    wbi_dat_o = {q3, q2, q1, q0};
            2'd1:    wbi_dat_o = {q0, q3, q2, q1};
            2'd2:    wbi_dat_o = {q1, q0, q3, q2};
            default: wbi_dat_o = {q2, q1, q0, q3};
        endcase
    end

endmodule
