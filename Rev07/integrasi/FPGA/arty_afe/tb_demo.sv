`timescale 1ns/1ps
module tb_demo #(parameter int FDT_ADVANCE=0);
reg clk=0, rst_n=0, afe_rx_in=1;
always #36.866 clk=~clk;
wire afe_tx_out, afe_tx_en, irq;
wire [3:0] led;
afe_demo_core #(.FDT_ADVANCE(FDT_ADVANCE)) core(.*);
reg [15:0] mem[0:255];
string edges, tracefile;
integer fd, result, level, txfd=0;
longint ps;
initial if ($value$plusargs("TRACE=%s", tracefile)) begin
    txfd=$fopen(tracefile,"w");
    if(!txfd) $fatal(1,"trace");
end
always @(afe_tx_out or afe_tx_en) if(txfd) $fdisplay(txfd,"%0.0f %0d %0d",$realtime*1000,afe_tx_en,afe_tx_out);
initial if ($value$plusargs("EDGES=%s",edges)) begin
    fd=$fopen(edges,"r"); if (!fd) $fatal(1,"edges");
    repeat(8) @(negedge clk); rst_n=1;
    while($fscanf(fd,"%d %d",ps,level)==2) begin
        if($realtime < ps/1000.0) #(ps/1000.0-$realtime);
        afe_rx_in=level[0];
    end
    $fclose(fd);
end else begin
    $readmemh("05_fpga/mem/rf_stimulus.mem",mem);
    repeat(8) @(negedge clk);
    rst_n=1;
    for(integer i=0; i<256 && mem[i]!=0; i=i+1) begin
        afe_rx_in=mem[i][15];
        repeat(mem[i][14:0]) @(negedge clk);
    end
end
integer frames=0, count, h1,h2, since_pause=0;
reg [7:0] data;
reg decoded;
reg [79:0] expected=80'hddb608d1c4b3a2040004;
integer idx=0;
always @(posedge afe_rx_in) since_pause=0;
always @(posedge clk) since_pause=since_pause+1;
initial forever begin
    @(posedge afe_tx_en);
    $display("reply %0d: last comparator rising edge to TX enable %0d Fc cycles", frames+1,since_pause);
    repeat(128) @(negedge clk);
    count=0;
    while(afe_tx_en) begin : symbol_group
        for(integer i=0;i<9;i++) begin
            h1=0; h2=0;
            repeat(64) begin if(afe_tx_out) h1++; @(negedge clk); end
            repeat(64) begin if(afe_tx_out) h2++; @(negedge clk); end
            if(h1==0 && h2==0 && i==0) disable symbol_group;
            if((h1==0)==(h2==0)) $fatal(1,"Manchester");
            decoded=(h1!=0);
            if(i<8) data[i]=decoded;
            else begin
                if((^data ^ decoded)!==1 || idx>=10 || data!==expected[idx*8+:8]) $fatal(1,"TX byte %0d = %h",idx,data);
                $display("TX %02h",data);
                idx++; count++;
            end
        end
    end
    if(count != (frames==0 ? 2 : frames==1 ? 5 : 3)) $fatal(1,"reply length");
    frames++;
    if(frames==1 && edges!="" && !$test$plusargs("ALL")) begin $display("PASS analog REQA to digital ATQA"); $finish; end
    if(frames==3) begin $display("PASS three replies"); $finish; end
end
initial begin #4000000; $fatal(1,"timeout, frames=%0d led=%b",frames,led); end
endmodule
