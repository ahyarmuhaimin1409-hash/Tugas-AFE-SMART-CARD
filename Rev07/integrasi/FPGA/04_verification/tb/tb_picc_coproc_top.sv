// =============================================================================
// Testbench   : tb_picc_coproc_top
// Role        : R4 System Integration Verification (R1+R2+R3+R4 + Firmware F2 Contract)
// Description : Exercises picc_coproc_top strictly via frozen 0x8000..0x800F
//               coproc_regs.h registers & exact F2 coproc.c driver sequence:
//                 0. Reset check: HW_ID=0xA1, CTRL=0x00, STATUS_LIVE=0x14
//                 1. REQA (0x26) -> ATQA (0x04, 0x00)
//                 2. ANTICOLLISION (0x93, 0x20) -> UID+BCC (04 A2 B3 C4 D1)
//                 3. SELECT (93 70 04 A2 B3 C4 D1 2F 60) -> SAK (0x08) + auto CRC-A (B6 DD)
//                    (verifying push-before-TX_CRC_EN order from coproc.c!)
//                 4. NEG-FDT: Late TX_ARM triggers STATUS_EVENT.FDT_LATE (bit 6)
//                 5. NEG-RESET: Reset during active TX immediately disables AFE
// =============================================================================
`timescale 1ns/1ps

module tb_picc_coproc_top;

    localparam real HALF_PERIOD = 36.873; // 13.56 MHz
    localparam int  BIT_CYCLES  = 128;
    localparam int  PAUSE_CYC   = 32;

    logic clk = 1'b0;
    always #(HALF_PERIOD) clk = ~clk;

    logic        rst_n;
    logic        afe_rx_in;
    logic        afe_tx_out;
    logic        afe_tx_en;
    logic [15:0] xdata_addr;
    logic        xdata_wr;
    logic        xdata_rd;
    logic [7:0]  xdata_wdata;
    logic [7:0]  xdata_rdata;
    logic        irq;

    picc_coproc_top #(.BASE_ADDR(16'h8000)) u_dut (
        .clk         (clk),
        .rst_n       (rst_n),
        .afe_rx_in   (afe_rx_in),
        .afe_tx_out  (afe_tx_out),
        .afe_tx_en   (afe_tx_en),
        .xdata_addr  (xdata_addr),
        .xdata_wr    (xdata_wr),
        .xdata_rd    (xdata_rd),
        .xdata_wdata (xdata_wdata),
        .xdata_rdata (xdata_rdata),
        .irq         (irq)
    );

    // Frozen XDATA register addresses (coproc_regs.h)
    localparam logic [15:0] REG_CTRL          = 16'h8000;
    localparam logic [15:0] REG_CMD           = 16'h8001;
    localparam logic [15:0] REG_STATUS_LIVE   = 16'h8002;
    localparam logic [15:0] REG_STATUS_EVENT  = 16'h8003;
    localparam logic [15:0] REG_RX_FIFO_DATA  = 16'h8004;
    localparam logic [15:0] REG_TX_FIFO_DATA  = 16'h8005;
    localparam logic [15:0] REG_RX_FIFO_COUNT = 16'h8006;
    localparam logic [15:0] REG_TX_FIFO_COUNT = 16'h8007;
    localparam logic [15:0] REG_RX_FRAME_INFO = 16'h8008;
    localparam logic [15:0] REG_TX_FRAME_CFG  = 16'h8009;
    localparam logic [15:0] REG_IRQ_ENABLE    = 16'h800A;
    localparam logic [15:0] REG_FDT_STATUS    = 16'h800B;
    localparam logic [15:0] REG_CRC_DATA_IN   = 16'h800C;
    localparam logic [15:0] REG_CRC_LO        = 16'h800D;
    localparam logic [15:0] REG_CRC_HI        = 16'h800E;
    localparam logic [15:0] REG_HW_ID_VER     = 16'h800F;

    int errors = 0;

    // -------------------------------------------------------------------------
    // 8051 MOVX Bus Helper Tasks (16-bit XDATA)
    // -------------------------------------------------------------------------
    task automatic movx_write(input logic [15:0] addr, input logic [7:0] data);
        @(negedge clk);
        xdata_addr  = addr;
        xdata_wdata = data;
        xdata_wr    = 1'b1;
        xdata_rd    = 1'b0;
        @(posedge clk);
        #1;
        xdata_wr    = 1'b0;
    endtask

    task automatic movx_read(input logic [15:0] addr, output logic [7:0] data);
        @(negedge clk);
        xdata_addr = addr;
        xdata_rd   = 1'b1;
        xdata_wr   = 1'b0;
        #1;
        data       = xdata_rdata;
        @(posedge clk);
        #1;
        xdata_rd   = 1'b0;
    endtask

    // -------------------------------------------------------------------------
    // PCD Modified Miller TX Helper
    // -------------------------------------------------------------------------
    logic prev_pcd_bit = 1'b0;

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

    task automatic send_pcd_byte(input logic [7:0] b);
        logic p;
        p = ~(^b);
        for (int i = 0; i < 8; i++) send_mm_bit(b[i]);
        send_mm_bit(p);
    endtask

    task automatic send_pcd_reqa();
        prev_pcd_bit = 1'b0;
        send_seq_z(); // SoF
        for (int i = 0; i < 7; i++) send_mm_bit(7'h26 >> i);
        send_mm_bit(1'b0);
        send_seq_y(); // EoF
    endtask

    // -------------------------------------------------------------------------
    // PCD Manchester Subcarrier Receiver Helper (checks PICC TX)
    // -------------------------------------------------------------------------
    task automatic pcd_recv_frame(output logic [7:0] rx_bytes [0:15], output int num_bytes);
        logic [7:0] cur_byte;
        logic       first_half_sub, second_half_sub;
        logic       bit_val;
        num_bytes = 0;

        wait (afe_tx_en == 1'b1);
        repeat (BIT_CYCLES) @(posedge clk);

        forever begin
            cur_byte = 8'h00;
            for (int i = 0; i < 9; i++) begin
                first_half_sub  = 1'b0;
                second_half_sub = 1'b0;

                for (int c = 0; c < BIT_CYCLES / 2; c++) begin
                    @(posedge clk);
                    if (afe_tx_out) first_half_sub = 1'b1;
                end
                for (int c = 0; c < BIT_CYCLES / 2; c++) begin
                    @(posedge clk);
                    if (afe_tx_out) second_half_sub = 1'b1;
                end

                if (!first_half_sub && !second_half_sub) return;

                bit_val = first_half_sub ? 1'b1 : 1'b0;
                if (i < 8) begin
                    cur_byte[i] = bit_val;
                end else begin
                    if ((^cur_byte ^ bit_val) !== 1'b1) begin
                        $display("[FAIL] PCD RX: Parity error on PICC byte 0x%02h", cur_byte);
                        errors++;
                    end
                    rx_bytes[num_bytes] = cur_byte;
                    num_bytes++;
                end
            end
        end
    endtask

    logic [7:0] rd_val = 8'h00;
    logic [7:0] pcd_rx [0:15] = '{default: 8'h00};
    int         pcd_cnt = 0;

    initial begin
        rst_n       = 1'b0;
        afe_rx_in   = 1'b1;
        xdata_addr  = 16'h0000;
        xdata_wr    = 1'b0;
        xdata_rd    = 1'b0;
        xdata_wdata = 8'h00;

        repeat (5) @(posedge clk);
        rst_n = 1'b1;
        @(posedge clk);

        // =====================================================================
        // STEP 0: Verify Firmware F1/F2 Boot & Reset Contract
        // =====================================================================
        movx_read(REG_HW_ID_VER, rd_val);
        if (rd_val !== 8'hA1) begin $display("[FAIL] HW_ID expected 0xA1, got %02h", rd_val); errors++; end
        movx_read(REG_CTRL, rd_val);
        if (rd_val !== 8'h00) begin $display("[FAIL] CTRL reset expected 0x00, got %02h", rd_val); errors++; end
        movx_read(REG_STATUS_LIVE, rd_val);
        if (rd_val !== 8'h14) begin $display("[FAIL] STATUS_LIVE reset expected 0x14, got %02h", rd_val); errors++; end
        $display("[PASS] Step 0: Firmware Boot Contract (HW_ID=0xA1, CTRL=0x00, STATUS_LIVE=0x14)");

        // Enable RX_DONE & FDT_LATE IRQ; enable RX_EN + SHORT_FRAME_EN (CTRL = 0x21, TX_EN=0)
        movx_write(REG_IRQ_ENABLE, 8'h41);
        movx_write(REG_CTRL, 8'h21);

        // =====================================================================
        // STEP 1: REQA (0x26) -> ATQA (0x04, 0x00)
        // =====================================================================
        fork
            begin
                send_pcd_reqa();
                pcd_recv_frame(pcd_rx, pcd_cnt);
            end
            begin
                wait (irq == 1'b1);
                movx_read(REG_RX_FIFO_COUNT, rd_val);
                if (rd_val[5:0] !== 6'd1) begin
                    $display("[FAIL] REQA RX_COUNT expected 1, got %0d", rd_val[5:0]);
                    errors++;
                end
                movx_read(REG_RX_FRAME_INFO, rd_val);
                if (rd_val[1] !== 1'b1 || rd_val[4:2] !== 3'd7) begin
                    $display("[FAIL] REQA RX_FRAME_INFO expected short=1 bits=7, got %02h", rd_val);
                    errors++;
                end
                movx_read(REG_RX_FIFO_DATA, rd_val);
                if (rd_val !== 8'h26) begin
                    $display("[FAIL] REQA data expected 0x26, got 0x%02h", rd_val);
                    errors++;
                end
                // Exact F2 sequence: W1C RX_DONE, push ATQA, enable TX_EN, CMD=TX_ARM
                movx_write(REG_STATUS_EVENT, 8'h01);
                movx_write(REG_TX_FIFO_DATA, 8'h04);
                movx_write(REG_TX_FIFO_DATA, 8'h00);
                movx_write(REG_TX_FRAME_CFG, 8'h02);
                movx_write(REG_CTRL, 8'h23); // SHORT_FRAME_EN | TX_EN | RX_EN
                movx_write(REG_CMD, 8'h01);  // TX_ARM
            end
        join

        if (pcd_cnt !== 2 || pcd_rx[0] !== 8'h04 || pcd_rx[1] !== 8'h00) begin
            $display("[FAIL] ATQA expected 04 00, got cnt=%0d %02h %02h", pcd_cnt, pcd_rx[0], pcd_rx[1]);
            errors++;
        end else begin
            $display("[PASS] Loop 1: REQA (0x26) -> ATQA (04 00)");
        end

        wait (!afe_tx_en);
        movx_write(REG_STATUS_EVENT, 8'h02); // W1C TX_DONE
        movx_write(REG_CTRL, 8'h21);         // Return TX_EN=0 fail-safe
        repeat (50) @(posedge clk);

        // =====================================================================
        // STEP 2: ANTICOLLISION (93 20) -> UID + BCC (04 A2 B3 C4 D1)
        // =====================================================================
        fork
            begin
                prev_pcd_bit = 1'b0;
                send_seq_z();
                send_pcd_byte(8'h93);
                send_pcd_byte(8'h20);
                send_mm_bit(1'b0);
                send_seq_y();
                pcd_recv_frame(pcd_rx, pcd_cnt);
            end
            begin
                wait (irq == 1'b1);
                movx_read(REG_RX_FIFO_DATA, rd_val); // 0x93
                movx_read(REG_RX_FIFO_DATA, rd_val); // 0x20
                movx_write(REG_STATUS_EVENT, 8'h01);
                movx_write(REG_TX_FIFO_DATA, 8'h04);
                movx_write(REG_TX_FIFO_DATA, 8'hA2);
                movx_write(REG_TX_FIFO_DATA, 8'hB3);
                movx_write(REG_TX_FIFO_DATA, 8'hC4);
                movx_write(REG_TX_FIFO_DATA, 8'hD1);
                movx_write(REG_TX_FRAME_CFG, 8'h05);
                movx_write(REG_CTRL, 8'h23);
                movx_write(REG_CMD, 8'h01);
            end
        join

        if (pcd_cnt !== 5 || pcd_rx[0] !== 8'h04 || pcd_rx[1] !== 8'hA2 ||
            pcd_rx[2] !== 8'hB3 || pcd_rx[3] !== 8'hC4 || pcd_rx[4] !== 8'hD1) begin
            $display("[FAIL] UID+BCC mismatch! cnt=%0d", pcd_cnt);
            errors++;
        end else begin
            $display("[PASS] Loop 2: SEL+NVB (93 20) -> UID+BCC (04 A2 B3 C4 D1)");
        end

        wait (!afe_tx_en);
        movx_write(REG_STATUS_EVENT, 8'h02);
        movx_write(REG_CTRL, 8'h21);
        repeat (50) @(posedge clk);

        // =====================================================================
        // STEP 3: SELECT (93 70 04 A2 B3 C4 D1 2F 60) -> SAK (0x08) + Auto CRC-A
        //         (Exact F2 order: push 0x08 BEFORE setting CTRL.TX_CRC_EN=1!)
        // =====================================================================
        fork
            begin
                prev_pcd_bit = 1'b0;
                send_seq_z();
                send_pcd_byte(8'h93);
                send_pcd_byte(8'h70);
                send_pcd_byte(8'h04);
                send_pcd_byte(8'hA2);
                send_pcd_byte(8'hB3);
                send_pcd_byte(8'hC4);
                send_pcd_byte(8'hD1);
                send_pcd_byte(8'h2F);
                send_pcd_byte(8'h60);
                send_mm_bit(1'b0);
                send_seq_y();
                pcd_recv_frame(pcd_rx, pcd_cnt);
            end
            begin
                wait (irq == 1'b1);
                movx_read(REG_RX_FIFO_COUNT, rd_val);
                if (rd_val[5:0] !== 6'd9) begin
                    $display("[FAIL] SELECT RX_COUNT expected 9, got %0d", rd_val[5:0]);
                    errors++;
                end
                movx_write(REG_STATUS_EVENT, 8'h01);
                movx_write(REG_CMD, 8'h04);          // RX_FLUSH
                // Push SAK=0x08 while CTRL.TX_CRC_EN is STILL 0 (exact coproc.c order!)
                movx_write(REG_TX_FIFO_DATA, 8'h08);
                movx_write(REG_TX_FRAME_CFG, 8'h01);
                movx_write(REG_CTRL, 8'h27);         // SHORT_FRAME_EN | TX_CRC_EN | TX_EN | RX_EN
                movx_write(REG_CMD, 8'h01);          // TX_ARM
            end
        join

        if (pcd_cnt !== 3 || pcd_rx[0] !== 8'h08 || pcd_rx[1] !== 8'hB6 || pcd_rx[2] !== 8'hDD) begin
            $display("[FAIL] SAK+CRC expected 08 B6 DD, got cnt=%0d %02h %02h %02h", pcd_cnt, pcd_rx[0], pcd_rx[1], pcd_rx[2]);
            errors++;
        end else begin
            $display("[PASS] Loop 3: SELECT -> SAK+CRC_A (%02h %02h %02h) [F2 push-before-CRC order verified]", pcd_rx[0], pcd_rx[1], pcd_rx[2]);
        end

        wait (!afe_tx_en);
        movx_write(REG_STATUS_EVENT, 8'h02);
        movx_write(REG_CTRL, 8'h21);
        repeat (50) @(posedge clk);

        // =====================================================================
        // STEP 4: Fault Injection NEG-FDT (Late TX_ARM -> STATUS_EVENT[6]=FDT_LATE)
        // =====================================================================
        send_pcd_reqa();
        wait (irq == 1'b1);
        movx_write(REG_STATUS_EVENT, 8'h01);
        movx_write(REG_CMD, 8'h04); // RX_FLUSH
        repeat (1500) @(posedge clk);
        movx_write(REG_TX_FIFO_DATA, 8'h04);
        movx_write(REG_CTRL, 8'h23);
        movx_write(REG_CMD, 8'h01); // Late TX_ARM!
        repeat (5) @(posedge clk);
        movx_read(REG_STATUS_EVENT, rd_val);
        if (rd_val[6] !== 1'b1 || afe_tx_en !== 1'b0) begin
            $display("[FAIL] NEG-FDT: Expected FDT_LATE=1 (bit 6) and afe_tx_en=0, got ev=%02h tx_en=%b", rd_val, afe_tx_en);
            errors++;
        end else begin
            $display("[PASS] NEG-FDT: Late TX_ARM caught cleanly (STATUS_EVENT.FDT_LATE=1, afe_tx_en=0)");
        end
        movx_write(REG_STATUS_EVENT, 8'h40);
        movx_write(REG_CMD, 8'h08);  // TX_FLUSH
        movx_write(REG_CTRL, 8'h21); // TX_EN=0

        // =====================================================================
        // STEP 5: Fault Injection NEG-RESET (Reset during active TX)
        // =====================================================================
        fork
            begin
                send_pcd_reqa();
            end
            begin
                wait (irq == 1'b1);
                movx_write(REG_STATUS_EVENT, 8'h01);
                movx_write(REG_TX_FIFO_DATA, 8'h04);
                movx_write(REG_TX_FIFO_DATA, 8'h00);
                movx_write(REG_CTRL, 8'h23);
                movx_write(REG_CMD, 8'h01);
            end
        join
        wait (afe_tx_en == 1'b1);
        repeat (100) @(posedge clk);
        @(negedge clk);
        rst_n = 1'b0;
        @(posedge clk);
        #1;
        if (afe_tx_en !== 1'b0 || afe_tx_out !== 1'b0) begin
            $display("[FAIL] NEG-RESET: AFE TX not disabled during reset!");
            errors++;
        end else begin
            $display("[PASS] NEG-RESET: Reset during active TX immediately forced afe_tx_en=0, afe_tx_out=0");
        end

        if (errors == 0) begin
            $display("=== ALL R4 FULL SYSTEM & FIRMWARE-ALIGNED FAULT TESTS PASSED ===");
        end else begin
            $display("=== SYSTEM TEST FAILED WITH %0d ERRORS ===", errors);
            $fatal(1);
        end
        $finish;
    end

endmodule
