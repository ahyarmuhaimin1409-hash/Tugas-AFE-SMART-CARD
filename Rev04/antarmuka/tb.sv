`timescale 1ns/1ps
module tb;
    logic clk=0, clear=1, start_word=0;
    logic [3:0] drive=0, vectors[0:4300];
    wire tx_mod,sync_pin,valid,err,bitval;
    afe_reference dut(clk,clear,start_word,drive[3],drive[2],drive[1],
                      tx_mod,sync_pin,valid,err,bitval);
    integer n,rx,expected_edges,expected_bad,i,edges=0,bad=0,count=0;
    logic last;
    string file_name, expected_bits, dump_file, decoded="";
    initial begin
        if (!$value$plusargs("FILE=%s",file_name) || !$value$plusargs("N=%d",n) ||
            !$value$plusargs("RX=%d",rx) || !$value$plusargs("EDGES=%d",expected_edges) ||
            !$value$plusargs("BAD=%d",expected_bad) || !$value$plusargs("BITS=%s",expected_bits) ||
            !$value$plusargs("DUMP=%s",dump_file)) $fatal(1,"Argumen belum lengkap");
        $readmemh(file_name,vectors,0,n-1);
        $dumpfile(dump_file); $dumpvars(0,tb);
        #4; clk=1; #1; clk=0; clear=0;
        for (i=0;i<n;i=i+1) begin
            drive=vectors[i]; start_word=(rx && i==400);
            #4;
            if (rx && i>400 && sync_pin!=last) edges=edges+1;
            last=sync_pin;
            if (!rx && tx_mod!=drive[0]) bad=bad+1;
            clk=1; #1;
            if (valid) begin
                count=count+1;
                if (err) decoded={decoded,"?"};
                else if (bitval) decoded={decoded,"1"};
                else decoded={decoded,"0"};
            end
            clk=0; #5;
        end
        if ((rx && (count!=4 || decoded!=expected_bits || edges!=expected_edges)) ||
            (!rx && bad!=expected_bad)) $fatal(1,"Hasil berbeda: %s edges=%0d bad=%0d",decoded,edges,bad);
        $display("Sesuai acuan %s %s edges=%0d bad=%0d",file_name,decoded,edges,bad);
        $finish;
    end
endmodule
