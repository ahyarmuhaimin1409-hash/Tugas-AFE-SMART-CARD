`timescale 1ns/1ps
module arty_afe_top(input wire CLK100MHZ, ck_rst, afe_rx_in,
    output wire afe_tx_out, afe_tx_en, irq, output wire [3:0] led);
    wire locked, fb, fbbuf, fc_raw, clk;
    MMCME2_BASE #(.CLKIN1_PERIOD(10.0), .DIVCLK_DIVIDE(5),
        .CLKFBOUT_MULT_F(54.25), .CLKOUT0_DIVIDE_F(80.0)) mmcm
        (.CLKIN1(CLK100MHZ), .RST(1'b0), .PWRDWN(1'b0),
         .CLKFBIN(fbbuf), .CLKFBOUT(fb), .CLKOUT0(fc_raw), .LOCKED(locked));
    BUFG fb_buf (.I(fb),.O(fbbuf));
    BUFG fc_buf (.I(fc_raw),.O(clk));
    wire reset_req = !ck_rst || !locked;
    (* ASYNC_REG = "TRUE" *) reg [2:0] release_pipe = 0;
    always @(posedge clk or posedge reset_req)
        if (reset_req) release_pipe <= 0;
        else release_pipe <= {release_pipe[1:0],1'b1};
    wire rst_n = release_pipe[2];
    wire mod_i, en_i, irq_i;
    wire [3:0] led_i;
    afe_demo_core core(.afe_tx_out(mod_i), .afe_tx_en(en_i), .irq(irq_i), .led(led_i), .*);
    assign afe_tx_en = rst_n && en_i;
    assign afe_tx_out = afe_tx_en && mod_i;
    assign irq = rst_n && irq_i;
    assign led = rst_n ? led_i : 4'b0000;
endmodule
