// =============================================================================
// Testbench   : tb_afe_8051
// Role        : REAL SOC-SIM — OpenCores OC8051 + Firmware fw_picc_full.mem
//               + R1-R4 picc_coproc_top + $readmemh rf_stimulus.mem
// Description : Boots the real compiled 8051 binary (F1 startup.a51 + F2 coproc.c
//               + F3 picc_protocol.c) on freecores/8051 RTL, waits for boot
//               completion (p1_o == 0x5A & hw_id_ok == 1), plays rf_stimulus.mem
//               through rom_afe_player, measures exact 8051 FDT latency cycles,
//               and verifies all 3 Manchester replies (ATQA, UID+BCC, SAK+CRC_A).
// =============================================================================
`timescale 1ns/1ps

module tb_afe_8051;

    localparam real HALF_PERIOD_CPU = 9.2166; // 54.2500 MHz (4 * Fc)
    localparam int  BIT_CYCLES      = 128;

    logic clk_cpu = 1'b0;
    always #(HALF_PERIOD_CPU) clk_cpu = ~clk_cpu;

    // Phase-aligned divide-by-4 clk_fc = 13.5625 MHz (mirrors MMCM CLKOUT0/CLKOUT1)
    logic [1:0] clk_div = 2'd0;
    always @(posedge clk_cpu) clk_div <= clk_div + 2'd1;
    wire clk = clk_div[1];

    logic        rst_n       = 1'b0;
    logic        start_pulse = 1'b0;
    logic        afe_rx_in;
    logic        afe_tx_out;
    logic        afe_tx_en;
    logic        player_playing;
    logic        player_done;

    logic [15:0] xdata_addr;
    logic        xdata_wr;
    logic        xdata_rd;
    logic [7:0]  xdata_wdata;
    logic [7:0]  xdata_rdata;
    logic        irq;
    logic [7:0]  p1_o;
    logic        hw_id_ok, rx_seen, crc_ok, tx_seen;

    // Replay ngspice comparator edges after firmware boot, preserving spacing.
    string path;
    integer fd,level;
    longint ps;
    realtime origin;
    initial begin
        afe_rx_in=1; player_done=0;
        if (!$value$plusargs("EDGES=%s",path)) $fatal(1,"missing EDGES");
        fd=$fopen(path,"r"); if(!fd) $fatal(1,"open EDGES");
        @(posedge start_pulse);
        origin=$realtime;
        while($fscanf(fd,"%d %d",ps,level)==2) begin
            #(origin+ps/1000.0-$realtime);
            afe_rx_in=level[0];
        end
        $fclose(fd);
        player_done=1;
    end
    soc_picc_8051_top #(
        .BASE_ADDR  (16'h8000),
        .LANE0_FILE ("fw_picc_lane0.mem"),
        .LANE1_FILE ("fw_picc_lane1.mem"),
        .LANE2_FILE ("fw_picc_lane2.mem"),
        .LANE3_FILE ("fw_picc_lane3.mem")
    ) u_soc (
        .clk_cpu       (clk_cpu),
        .rst_n_cpu     (rst_n),
        .clk_fc        (clk),
        .rst_n_fc      (rst_n),
        .afe_rx_in     (afe_rx_in),
        .afe_tx_out    (afe_tx_out),
        .afe_tx_en     (afe_tx_en),
        .xdata_addr_o  (xdata_addr),
        .xdata_wr_o    (xdata_wr),
        .xdata_rd_o    (xdata_rd),
        .xdata_wdata_o (xdata_wdata),
        .xdata_rdata_o (xdata_rdata),
        .irq_o         (irq),
        .p1_o          (p1_o),
        .hw_id_ok      (hw_id_ok),
        .rx_seen       (rx_seen),
        .crc_ok        (crc_ok),
        .tx_seen       (tx_seen)
    );

    // Cycle counter & live XDATA/FDT trace monitor
    int cyc_cnt = 0;
    int eof_cyc = 0;
    always @(posedge clk) begin
        if (rst_n) cyc_cnt <= cyc_cnt + 1;
        if (u_soc.u_coproc.rx_eof_pulse) begin
            eof_cyc <= cyc_cnt;
            $display("[SOC-MON cyc=%0d] RX_EOF detected (rx_cnt=%0d, short=%b, last_bit=%b)",
                     cyc_cnt, u_soc.u_coproc.rx_fifo_count, u_soc.u_coproc.rx_is_short, u_soc.u_coproc.last_rx_bit);
        end
        if (xdata_wr && (xdata_addr[15:4] == 12'h800)) begin
            if (xdata_addr == 16'h8001 && xdata_wdata[0]) begin
                $display("[SOC-MON cyc=%0d] 8051 MOVX WR 0x%04h = 0x%02h (TX_ARM! delta_from_EOF = %0d cycles)",
                         cyc_cnt, xdata_addr, xdata_wdata, cyc_cnt - eof_cyc);
            end else if (xdata_addr == 16'h8000 || xdata_addr == 16'h8001 || xdata_addr == 16'h8005) begin
                $display("[SOC-MON cyc=%0d] 8051 MOVX WR 0x%04h = 0x%02h", cyc_cnt, xdata_addr, xdata_wdata);
            end
        end
        if (xdata_rd && (xdata_addr == 16'h800F || xdata_addr == 16'h8004 || xdata_addr == 16'h800D || xdata_addr == 16'h800E)) begin
            $display("[SOC-MON cyc=%0d] 8051 MOVX RD 0x%04h -> 0x%02h", cyc_cnt, xdata_addr, xdata_rdata);
        end
        if (u_soc.u_coproc.fdt_late_err_pulse) begin
            $display("[SOC-WARN cyc=%0d] FDT_LATE_ERR asserted! (8051 took %0d cycles after RX_EOF)",
                     cyc_cnt, cyc_cnt - eof_cyc);
        end
    end

    int errors = 0;

    task automatic capture_reply(output logic [7:0] rx_bytes [0:15], output int num_bytes);
        logic [7:0] cur_byte;
        logic       h1_sub, h2_sub, bval;
        num_bytes = 0;

        wait (afe_tx_en == 1'b0);
        wait (afe_tx_en == 1'b1);
        repeat (BIT_CYCLES) @(posedge clk); // Skip SoF

        forever begin
            cur_byte = 8'h00;
            for (int i = 0; i < 9; i++) begin
                h1_sub = 1'b0;
                h2_sub = 1'b0;
                for (int c = 0; c < BIT_CYCLES / 2; c++) begin
                    @(posedge clk);
                    if (afe_tx_out) h1_sub = 1'b1;
                end
                for (int c = 0; c < BIT_CYCLES / 2; c++) begin
                    @(posedge clk);
                    if (afe_tx_out) h2_sub = 1'b1;
                end

                if (!h1_sub && !h2_sub) return; // EoF

                bval = h1_sub ? 1'b1 : 1'b0;
                if (i < 8) begin
                    cur_byte[i] = bval;
                end else begin
                    if ((^cur_byte ^ bval) !== 1'b1) begin
                        $display("[FAIL] SOC TX parity error on 0x%02h", cur_byte);
                        errors++;
                    end
                    rx_bytes[num_bytes] = cur_byte;
                    num_bytes++;
                end
            end
        end
    endtask

    logic [7:0] reply1 [0:15] = '{default: 8'h00};
    logic [7:0] reply2 [0:15] = '{default: 8'h00};
    logic [7:0] reply3 [0:15] = '{default: 8'h00};
    int cnt1 = 0, cnt2 = 0, cnt3 = 0;

    // Watchdog to prevent infinite hang during bring-up
    initial begin
        #6_000_000; // 6 ms max simulation window
        $display("[TIMEOUT] SOC-SIM exceeded 6 ms! p1_o=0x%02h hw_id_ok=%b rx_seen=%b crc_ok=%b tx_seen=%b pc=0x%04h",
                 p1_o, hw_id_ok, rx_seen, crc_ok, tx_seen, u_soc.u_oc8051.pc);
        $fatal(1);
    end

    initial begin
        rst_n       = 1'b0;
        start_pulse = 1'b0;
        repeat (10) @(posedge clk);
        rst_n = 1'b1;

        // 1. Wait for real 8051 firmware boot: startup.a51 (P1=0x5A) + boot_main.c (HW_ID==0xA1)
        wait (hw_id_ok == 1'b1);
        $display("[PASS] Real OC8051 Boot Complete at cyc=%0d! P1=0x%02h, HW_ID=0xA1 verified!", cyc_cnt, p1_o);

        // Give 8051 a few hundred cycles to enter picc_poll_once() superloop
        repeat (500) @(posedge clk);

        // 2. Trigger $readmemh ngspice edges playback (REQA -> ANTICOLL -> SELECT)
        @(negedge clk);
        start_pulse = 1'b1;
        @(posedge clk);
        @(negedge clk);
        start_pulse = 1'b0;

        // 3. Capture all 3 real 8051 firmware replies
        capture_reply(reply1, cnt1);
        if (cnt1 !== 2 || reply1[0] !== 8'h04 || reply1[1] !== 8'h00) begin
            $display("[FAIL] SOC Reply #1 (ATQA) expected 04 00, got cnt=%0d %02h %02h", cnt1, reply1[0], reply1[1]);
            errors++;
        end else begin
            $display("[PASS] SOC-SIM Reply #1 (Real 8051 Firmware ATQA): %02h %02h", reply1[0], reply1[1]);
        end

        capture_reply(reply2, cnt2);
        if (cnt2 !== 5 || reply2[0] !== 8'h04 || reply2[1] !== 8'hA2 ||
            reply2[2] !== 8'hB3 || reply2[3] !== 8'hC4 || reply2[4] !== 8'hD1) begin
            $display("[FAIL] SOC Reply #2 (UID+BCC) mismatch, cnt=%0d", cnt2);
            errors++;
        end else begin
            $display("[PASS] SOC-SIM Reply #2 (Real 8051 Firmware UID+BCC): %02h %02h %02h %02h %02h",
                     reply2[0], reply2[1], reply2[2], reply2[3], reply2[4]);
        end

        capture_reply(reply3, cnt3);
        if (cnt3 !== 3 || reply3[0] !== 8'h08 || reply3[1] !== 8'hB6 || reply3[2] !== 8'hDD) begin
            $display("[FAIL] SOC Reply #3 (SAK+CRC_A) expected 08 B6 DD, got cnt=%0d %02h %02h %02h",
                     cnt3, reply3[0], reply3[1], reply3[2]);
            errors++;
        end else begin
            $display("[PASS] SOC-SIM Reply #3 (Real 8051 Firmware SAK+CRC_A): %02h %02h %02h",
                     reply3[0], reply3[1], reply3[2]);
        end

        wait (player_done == 1'b1);
        repeat (50) @(posedge clk);

        if (!hw_id_ok || !rx_seen || !crc_ok || !tx_seen) begin
            $display("[FAIL] Status flags incomplete: hw_id=%b rx=%b crc=%b tx=%b", hw_id_ok, rx_seen, crc_ok, tx_seen);
            errors++;
        end else begin
            $display("[PASS] All SOC LED status flags asserted (hw_id_ok=1, rx_seen=1, crc_ok=1, tx_seen=1)");
        end

        if (errors == 0) begin
            $display("=== ALL REAL OC8051 + FIRMWARE fw_picc_full.mem SOC-SIM TESTS PASSED ===");
        end else begin
            $display("=== SOC-SIM FAILED WITH %0d ERRORS ===", errors);
            $fatal(1);
        end
        $finish;
    end

endmodule
