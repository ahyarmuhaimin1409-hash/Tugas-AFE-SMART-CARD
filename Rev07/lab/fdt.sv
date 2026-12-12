// Training DUT only. EOF is a synchronous one-cycle strobe. Active-high reset.
`timescale 1ns/1ps
module scheduler(input wire clk,reset,eof,anchor,req,sub,
                 input wire signed [31:0] skew, input wire bypass,
                 output reg permit,output wire gate);
  integer left;
  always @(posedge clk) begin
    if (reset && !bypass) begin permit<=0; left<=0; end
    else if (eof) begin
      // ceil(N*100/13.56) in integer ticks
      left<=((anchor ? 1236 : 1172)*10000+1355)/1356+skew;
      permit<=0;
    end else if (left>0) begin
      left<=left-1;
      if (left==1) permit<=1;
    end
  end
  assign gate=permit && req && sub && (bypass || !reset);
endmodule
module tb;
 reg clk=0,reset=1,eof=0,anchor=0,req=1,sub=1,bypass=0;
 integer mode,offset,n,skew=0;
 wire permit,gate;
 scheduler d(.*);
 always #5 clk=~clk;
 always @(eof or permit or req or sub or reset or gate)
   $strobe("%0d %b %b %b %b %b %b",$time,eof,permit,req,sub,reset,gate);
 initial begin
  if (!$value$plusargs("N=%d",n) || !$value$plusargs("O=%d",offset) || !$value$plusargs("M=%d",mode)) $fatal(1);
  anchor=n==1236;
  // Bypass activates after initialization, injecting only a runtime fault.
  skew=mode==1 ? -1 : (mode==2 ? 1 : 0);
  req=mode!=6;
  repeat(offset) @(negedge clk);
  reset=0; eof=1; bypass=mode==3;
  @(negedge clk);eof=0;
  wait(permit===1);
  if (mode==7) #100 req=0;
  if (mode==3 || mode==4) #200 reset=1;
  if (mode==5) #750 reset=1;
  #1600; $finish;
 end
 initial begin wait(permit===1); forever #589.9705 sub=~sub; end
 initial begin #150000; $fatal(1); end
endmodule
