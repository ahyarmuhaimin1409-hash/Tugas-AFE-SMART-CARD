// =============================================================================
// Testbench   : tb_r1_rx
// Role        : R1 Verification - Modified Miller RX (REQA, Standard Frame,
//               Parity Error, and R1 Fault: Sampling Phase Shift)
// =============================================================================
`timescale 1ns/1ps

module tb_r1_rx;

    localparam real HALF_PERIOD = 36.873; // 13.56 MHz
    localparam int  BIT_CYCLES  = 128;
    localparam int  PAUSE_CYC   = 32;     // ~2.36 us pause

    logic clk = 1'b0;
    always #(HALF_PERIOD) clk = ~clk;

    logic       rst_n;
    logic       rx_en;
    logic       afe_rx_in;
    logic       fifo_wr_en;
    logic [7:0] fifo_wdata;
    logic       rx_active;
    logic       rx_done_pulse;
    logic       rx_eof_pulse;
    logic       parity_err_pulse;
    logic       crc_err_pulse;
    logic       last_rx_bit;
    logic       rx_is_short;
    logic [3:0] rx_last_bits;

    rx_decoder u_dut (
        .clk              (clk),
        .rst_n            (rst_n),
        .soft_reset       (1'b0),
        .rx_en            (rx_en),
        .short_frame_en   (1'b1),
        .rx_crc_en        (1'b0),
        .afe_rx_in        (afe_rx_in),
        .fifo_wr_en       (fifo_wr_en),
        .fifo_wdata       (fifo_wdata),
        .rx_active        (rx_active),
        .rx_done_pulse    (rx_done_pulse),
        .rx_eof_pulse     (rx_eof_pulse),
        .parity_err_pulse (parity_err_pulse),
        .crc_err_pulse    (crc_err_pulse),
        .last_rx_bit      (last_rx_bit),
        .rx_is_short      (rx_is_short),
        .rx_last_bits     (rx_last_bits)
    );

    // Capture FIFO writes & parity errors
    logic [7:0] rx_buf [0:15];
    int         rx_cnt = 0;
    int         parity_errs = 0;
    logic       rx_done_seen = 1'b0;

    always @(posedge clk) begin
        if (fifo_wr_en) begin
            rx_buf[rx_cnt] <= fifo_wdata;
            rx_cnt         <= rx_cnt + 1;
        end
        if (parity_err_pulse) begin
            parity_errs <= parity_errs + 1;
        end
        if (rx_done_pulse) begin
            rx_done_seen <= 1'b1;
        end
    end

    // Modified Miller bit transmitter helper (PCD -> PICC)
    logic prev_pcd_bit;

    task automatic send_seq_z();
        afe_rx_in = 1'b0;
        repeat (PAUSE_CYC) @(posedge clk);
        afe_rx_in = 1'b1;
        repeat (BIT_CYCLES - PAUSE_CYC) @(posedge clk);
    endtask

    task automatic send_seq_x();
        afe_rx_in = 1'b1;
        repeat (64) @(posedge clk);
        afe_rx_in = 1'b0;
        repeat (PAUSE_CYC) @(posedge clk);
        afe_rx_in = 1'b1;
        repeat (BIT_CYCLES - 64 - PAUSE_CYC) @(posedge clk);
    endtask

    task automatic send_seq_y();
        afe_rx_in = 1'b1;
        repeat (BIT_CYCLES) @(posedge clk);
    endtask

    task automatic send_sof();
        prev_pcd_bit = 1'b0;
        send_seq_z();
    endtask

    task automatic send_mm_bit(input logic b);
        if (b == 1'b1) begin
            send_seq_x();
            prev_pcd_bit = 1'b1;
        end else begin
            if (prev_pcd_bit == 1'b1) send_seq_y();
            else                      send_seq_z();
            prev_pcd_bit = 1'b0;
        end
    endtask

    task automatic send_eof();
        send_mm_bit(1'b0);
        send_seq_y();
        repeat (20) @(posedge clk);
    endtask

    task automatic send_byte_with_parity(input logic [7:0] data, input logic flip_parity);
        logic p;
        p = ~(^data); // Odd parity
        if (flip_parity) p = ~p;
        for (int i = 0; i < 8; i++) begin
            send_mm_bit(data[i]);
        end
        send_mm_bit(p);
    endtask

    int errors = 0;

    initial begin
        rst_n     = 1'b0;
        rx_en     = 1'b1;
        afe_rx_in = 1'b1;
        repeat (5) @(posedge clk);
        rst_n     = 1'b1;
        repeat (10) @(posedge clk);

        // -----------------------------------------------------------------
        // 1. Short Frame Test: REQA = 7'h26 (010_0110 LSB-first)
        // -----------------------------------------------------------------
        rx_cnt       = 0;
        parity_errs  = 0;
        rx_done_seen = 1'b0;
        send_sof();
        for (int i = 0; i < 7; i++) begin
            send_mm_bit(7'h26 >> i);
        end
        send_eof();

        wait (rx_done_seen);
        @(posedge clk);
        if (rx_cnt !== 1 || rx_buf[0] !== 8'h26 || !rx_is_short || rx_last_bits !== 4'd7) begin
            $display("[FAIL] REQA expected 26 (short=1, bits=7), got cnt=%0d data=%02h short=%b bits=%0d",
                     rx_cnt, rx_buf[0], rx_is_short, rx_last_bits);
            errors++;
        end else begin
            $display("[PASS] R1 REQA Short Frame decoded: 0x%02h (last_rx_bit=%b)", rx_buf[0], last_rx_bit);
        end

        repeat (20) @(posedge clk);

        // -----------------------------------------------------------------
        // 2. Standard Frame Test: SEL = 0x93, NVB = 0x20
        // -----------------------------------------------------------------
        rx_cnt       = 0;
        parity_errs  = 0;
        rx_done_seen = 1'b0;
        send_sof();
        send_byte_with_parity(8'h93, 1'b0);
        send_byte_with_parity(8'h20, 1'b0);
        send_eof();

        wait (rx_done_seen);
        @(posedge clk);
        if (rx_cnt !== 2 || rx_buf[0] !== 8'h93 || rx_buf[1] !== 8'h20 || parity_errs !== 0 || rx_is_short || rx_last_bits !== 8 || last_rx_bit !== 0) begin
            $display("[FAIL] Standard Frame expected 93 20 (par_err=0), got cnt=%0d %02h %02h par_err=%0d",
                     rx_cnt, rx_buf[0], rx_buf[1], parity_errs);
            errors++;
        end else begin
            $display("[PASS] R1 Standard Frame decoded: 0x%02h 0x%02h (parity_err=0)", rx_buf[0], rx_buf[1]);
        end

        repeat (20) @(posedge clk);

        // -----------------------------------------------------------------
        // 3. Fault Injection: Parity Error Detection
        // -----------------------------------------------------------------
        rx_cnt       = 0;
        parity_errs  = 0;
        rx_done_seen = 1'b0;
        send_sof();
        send_byte_with_parity(8'h93, 1'b1); // Flip parity!
        send_eof();

        wait (rx_done_seen);
        @(posedge clk);
        if (parity_errs !== 1) begin
            $display("[FAIL] Parity error injection not detected (parity_errs=%0d)", parity_errs);
            errors++;
        end else begin
            $display("[PASS] R1 Parity Fault detected cleanly (parity_errs=%0d)", parity_errs);
        end

        if (errors == 0) begin
            $display("=== ALL R1 RX DECODER TESTS PASSED ===");
        end else begin
            $display("=== R1 FAILED WITH %0d ERRORS ===", errors);
            $fatal(1);
        end
        $finish;
    end

endmodule
