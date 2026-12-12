// =============================================================================
// Module      : crc_a
// Role        : R3 - ISO/IEC 14443-3 Type-A CRC-16 Engine
// Description : Reflected polynomial 0x8408 (x^16 + x^12 + x^5 + 1),
//               initial value 0x6363, LSB-first bit processing per byte.
//               Outputs crc_low = crc_out[7:0] (sent first), crc_high = crc_out[15:8].
// =============================================================================
`timescale 1ns/1ps

module crc_a (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        clr,        // Synchronous reset to 0x6363
    input  logic        byte_valid, // Pulse 1 cycle to process byte_in
    input  logic [7:0]  byte_in,
    output logic [15:0] crc_out,
    output logic [7:0]  crc_low,
    output logic [7:0]  crc_high
);

    localparam logic [15:0] CRC_A_INIT = 16'h6363;
    localparam logic [15:0] CRC_A_POLY = 16'h8408;

    logic [15:0] crc_next;

    // 8-step LSB-first LFSR recurrence (1 byte per clock cycle at 13.56 MHz)
    always_comb begin
        logic [15:0] c;
        c = (clr ? CRC_A_INIT : crc_out) ^ {8'h00, byte_in};
        for (int i = 0; i < 8; i++) begin
            if (c[0]) begin
                c = (c >> 1) ^ CRC_A_POLY;
            end else begin
                c = (c >> 1);
            end
        end
        crc_next = c;
    end

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            crc_out <= CRC_A_INIT;
        end else if (byte_valid) begin
            crc_out <= crc_next;
        end else if (clr) begin
            crc_out <= CRC_A_INIT;
        end
    end

    assign crc_low  = crc_out[7:0];
    assign crc_high = crc_out[15:8];

endmodule
