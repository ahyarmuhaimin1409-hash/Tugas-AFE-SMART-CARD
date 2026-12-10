// Rev04: keluaran comparator AFE (hasil ngspice) diputar ulang ke rx_decoder.sv R1 asli.
// Tepi dibaca dari file "waktu_ps level"; clock 13,56 MHz asinkron dengan offset fase +PHASE_PS.
`timescale 1ns/1ps
module tb_afe_ke_r1;
    localparam real HALF = 36.873;
    logic clk = 1'b0, rst_n = 1'b0, afe_rx_in = 1'b1;
    logic fifo_wr_en, rx_active, rx_done_pulse, rx_eof_pulse, parity_err_pulse, crc_err_pulse;
    logic last_rx_bit, rx_is_short;
    logic [7:0] fifo_wdata;
    logic [3:0] rx_last_bits;
    integer phase_ps = 0;

    rx_decoder dut (.clk(clk), .rst_n(rst_n), .soft_reset(1'b0), .rx_en(1'b1),
        .short_frame_en(1'b1), .rx_crc_en(1'b0), .afe_rx_in(afe_rx_in),
        .fifo_wr_en(fifo_wr_en), .fifo_wdata(fifo_wdata), .rx_active(rx_active),
        .rx_done_pulse(rx_done_pulse), .rx_eof_pulse(rx_eof_pulse),
        .parity_err_pulse(parity_err_pulse), .crc_err_pulse(crc_err_pulse),
        .last_rx_bit(last_rx_bit), .rx_is_short(rx_is_short), .rx_last_bits(rx_last_bits));

    initial begin
        void'($value$plusargs("PHASE_PS=%d", phase_ps));
        #(phase_ps / 1000.0);
        forever #(HALF) clk = ~clk;
    end
    initial begin repeat (8) @(posedge clk); rst_n = 1'b1; end

    // Putar ulang tepi dari ngspice
    integer fd, code, lvl;
    longint t_ps;
    string edges;
    initial begin
        if (!$value$plusargs("EDGES=%s", edges)) $fatal(1, "+EDGES= wajib");
        fd = $fopen(edges, "r");
        if (fd == 0) $fatal(1, "file tepi tidak ada");
        while (!$feof(fd)) begin
            code = $fscanf(fd, "%d %d\n", t_ps, lvl);
            if (code == 2) begin
                if ($realtime < t_ps / 1000.0) #(t_ps / 1000.0 - $realtime);
                afe_rx_in = lvl[0];
            end
        end
        #60000;  // >= 3 slot setelah tepi terakhir agar EOF (Y setelah 0) sempat diputuskan
        $display("SELESAI");
        $finish;
    end

    always @(posedge clk) begin
        if (fifo_wr_en)       $display("BYTE %02h", fifo_wdata);
        if (parity_err_pulse) $display("PARITY_ERR");
        if (rx_eof_pulse)     $display("EOF short=%0d bits=%0d", rx_is_short, rx_last_bits);
    end
endmodule
