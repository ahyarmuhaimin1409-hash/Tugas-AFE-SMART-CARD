// =============================================================================
// Module      : fifo_sync
// Role        : R3 - Synchronous FIFO Buffer (8x32 default, FWFT read)
// Description : Single-clock (13.56 MHz) FIFO with simultaneous R/W safety,
//               overflow/underflow pulse detection, and synchronous flush.
// =============================================================================
`timescale 1ns/1ps

module fifo_sync #(
    parameter int WIDTH = 8,
    parameter int DEPTH = 32,
    parameter int PTR_W = $clog2(DEPTH)
) (
    input  logic               clk,
    input  logic               rst_n,
    input  logic               flush,
    input  logic               wr_en,
    input  logic               rd_en,
    input  logic [WIDTH-1:0]   din,
    output logic [WIDTH-1:0]   dout,
    output logic               full,
    output logic               empty,
    output logic [PTR_W:0]     count,
    output logic               ovf_pulse,
    output logic               udf_pulse
);

    logic [WIDTH-1:0] mem [0:DEPTH-1];
    logic [PTR_W-1:0] wp;
    logic [PTR_W-1:0] rp;

    logic do_write;
    logic do_read;

    assign full     = (count == DEPTH[PTR_W:0]);
    assign empty    = (count == '0);
    assign do_write = wr_en && !full;
    assign do_read  = rd_en && !empty;

    // First-Word Fall-Through (FWFT) output for zero-bubble 8051 MOVX & TX fetch
    assign dout = empty ? '0 : mem[rp];

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            wp        <= '0;
            rp        <= '0;
            count     <= '0;
            ovf_pulse <= 1'b0;
            udf_pulse <= 1'b0;
        end else if (flush) begin
            wp        <= '0;
            rp        <= '0;
            count     <= '0;
            ovf_pulse <= 1'b0;
            udf_pulse <= 1'b0;
        end else begin
            ovf_pulse <= wr_en && full;
            udf_pulse <= rd_en && empty;

            if (do_write) begin
                mem[wp] <= din;
                wp      <= (wp == PTR_W'(DEPTH - 1)) ? '0 : (wp + 1'b1);
            end

            if (do_read) begin
                rp <= (rp == PTR_W'(DEPTH - 1)) ? '0 : (rp + 1'b1);
            end

            case ({do_write, do_read})
                2'b10:   count <= count + 1'b1;
                2'b01:   count <= count - 1'b1;
                default: count <= count; // Simultaneous R/W or idle keeps count
            endcase
        end
    end

endmodule
