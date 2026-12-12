// =============================================================================
// Module      : soc_picc_8051_top
// Role        : Full ISO/IEC 14443-A Smart Card SoC (OpenCores OC8051 + Firmware
//               F1-F3 ROM + R1-R4 PICC Coprocessor)
// Architecture: Dual-clock MMCM SoC:
//                 - clk_cpu (54.25 MHz = 4x Fc): OpenCores OC8051 + 8 KB FW ROM
//                   so SDCC-compiled C firmware meets ISO 14443-A FDT (86.4 us)
//                   with generous margin on REQA, ANTICOLLISION, and SELECT.
//                 - clk_fc  (13.5625 MHz = 1x Fc): R1-R4 PICC Coprocessor (exact
//                   ISO 14443-2/3 bit timing, 847.5 kHz subcarrier, 1172/1236 FDT).
//               Connected via a clean 2-FF toggle-handshake CDC Wishbone->XDATA
//               bridge guaranteeing exactly 1 XDATA strobe per MOVX instruction.
// =============================================================================
`timescale 1ns/1ps

module soc_picc_8051_top #(
    parameter int FDT_ADVANCE = 0,
    parameter logic [15:0] BASE_ADDR  = 16'h8000,
    parameter string       LANE0_FILE = "fw_picc_lane0.mem",
    parameter string       LANE1_FILE = "fw_picc_lane1.mem",
    parameter string       LANE2_FILE = "fw_picc_lane2.mem",
    parameter string       LANE3_FILE = "fw_picc_lane3.mem"
) (
    input  logic        clk_cpu,      // 54.25 MHz (4 * Fc) for OC8051 + ROM
    input  logic        rst_n_cpu,    // Active-low reset synced to clk_cpu
    input  logic        clk_fc,       // 13.5625 MHz (Fc) for R1-R4 coprocessor
    input  logic        rst_n_fc,     // Active-low reset synced to clk_fc

    // Analog Front-End (AFE) boundary (clk_fc domain)
    input  logic        afe_rx_in,
    output logic        afe_tx_out,
    output logic        afe_tx_en,

    // Observable SoC debug / LED / ILA ports (clk_fc domain)
    output logic [15:0] xdata_addr_o,
    output logic        xdata_wr_o,
    output logic        xdata_rd_o,
    output logic [7:0]  xdata_wdata_o,
    output logic [7:0]  xdata_rdata_o,
    output logic        irq_o,
    output logic [7:0]  p1_o,         // 8051 Port 1 (startup.a51 heartbeat = 0x5A)
    output logic        hw_id_ok,     // Latched when 8051 reads 0x800F == 0xA1
    output logic        rx_seen,      // Latched when 8051 pops RX FIFO (0x8004)
    output logic        crc_ok,       // Latched when 8051 reads SELECT CRC 0x2F60
    output logic        tx_seen       // Latched when PICC transmits via AFE
);

    logic wb_rst_cpu;
    assign wb_rst_cpu = ~rst_n_cpu;

    // -------------------------------------------------------------------------
    // 1. OpenCores OC8051 Instruction Bus (CODE ROM: fw_picc_full @ clk_cpu)
    // -------------------------------------------------------------------------
    logic [15:0] wbi_adr;
    logic [31:0] wbi_dat;
    logic        wbi_stb;
    logic        wbi_cyc;
    logic        wbi_ack;

    oc8051_fw_rom #(
        .LANE0_FILE (LANE0_FILE),
        .LANE1_FILE (LANE1_FILE),
        .LANE2_FILE (LANE2_FILE),
        .LANE3_FILE (LANE3_FILE)
    ) u_fw_rom (
        .clk       (clk_cpu),
        .rst       (wb_rst_cpu),
        .wbi_adr_i (wbi_adr),
        .wbi_stb_i (wbi_stb),
        .wbi_dat_o (wbi_dat),
        .wbi_ack_o (wbi_ack)
    );

    // -------------------------------------------------------------------------
    // 2. OpenCores OC8051 Soft-Core (@ clk_cpu = 4 * Fc)
    // -------------------------------------------------------------------------
    logic [15:0] wbd_adr;
    logic [7:0]  wbd_dat_o;
    logic [7:0]  wbd_dat_i;
    logic        wbd_we;
    logic        wbd_stb;
    logic        wbd_cyc;
    logic        wbd_ack;

    logic [7:0]  p0_out, p1_out, p2_out, p3_out;
    logic        txd_unused;

    oc8051_top u_oc8051 (
        .wb_rst_i  (wb_rst_cpu),
        .wb_clk_i  (clk_cpu),

        // CODE ROM Wishbone master
        .wbi_adr_o (wbi_adr),
        .wbi_dat_i (wbi_dat),
        .wbi_stb_o (wbi_stb),
        .wbi_ack_i (wbi_ack),
        .wbi_cyc_o (wbi_cyc),
        .wbi_err_i (1'b0),

        // XDATA (MOVX) Wishbone master
        .wbd_dat_i (wbd_dat_i),
        .wbd_dat_o (wbd_dat_o),
        .wbd_adr_o (wbd_adr),
        .wbd_we_o  (wbd_we),
        .wbd_ack_i (wbd_ack),
        .wbd_stb_o (wbd_stb),
        .wbd_cyc_o (wbd_cyc),
        .wbd_err_i (1'b0),

        // Interrupts (active-low idle; firmware polls STATUS_EVENT)
        .int0_i    (1'b1),
        .int1_i    (1'b1),

        // 8051 I/O ports
        .p0_i      (8'hFF),
        .p0_o      (p0_out),
        .p1_i      (8'hFF),
        .p1_o      (p1_out),
        .p2_i      (8'hFF),
        .p2_o      (p2_out),
        .p3_i      (8'hFF),
        .p3_o      (p3_out),

        // Unused UART / Timers
        .rxd_i     (1'b1),
        .txd_o     (txd_unused),
        .t0_i      (1'b0),
        .t1_i      (1'b0),
        .t2_i      (1'b0),
        .t2ex_i    (1'b0),

        // External Access = 0 -> fetch all CODE from external u_fw_rom
        .ea_in     (1'b0)
    );

    assign p1_o = p1_out;

    // -------------------------------------------------------------------------
    // 3. Synchronous MMCM-Aligned Wishbone (clk_cpu=4*Fc) <-> XDATA (clk_fc=Fc)
    //    Both clocks are phase-aligned outputs of the same MMCME2_BASE.
    //    1-FF capture stage on each side ensures req_addr_hold / rdata_hold_fc
    //    are 100% stable before sampling, with ~2 Fc-cycle MOVX latency.
    // -------------------------------------------------------------------------
    logic        cpu_busy;
    logic        req_tog_cpu;
    logic [15:0] req_addr_hold;
    logic [7:0]  req_wdata_hold;
    logic        req_we_hold;
    logic        ack_sync_cpu, ack_prev_cpu;
    logic        wbd_ack_r;
    logic [7:0]  wbd_dat_r;

    logic        req_sync_fc, req_prev_fc;
    logic        ack_tog_fc;
    logic [7:0]  rdata_hold_fc;

    logic        fc_fire;
    logic        xdata_wr_fc;
    logic        xdata_rd_fc;
    logic [7:0]  xdata_rdata_fc;
    logic        irq_fc;

    // CPU domain FSM (54.25 MHz = 4 * Fc)
    always_ff @(posedge clk_cpu) begin
        if (!rst_n_cpu) begin
            cpu_busy       <= 1'b0;
            req_tog_cpu    <= 1'b0;
            req_addr_hold  <= 16'h0000;
            req_wdata_hold <= 8'h00;
            req_we_hold    <= 1'b0;
            ack_sync_cpu   <= 1'b0;
            ack_prev_cpu   <= 1'b0;
            wbd_ack_r      <= 1'b0;
            wbd_dat_r      <= 8'h00;
        end else begin
            ack_sync_cpu <= ack_tog_fc;
            ack_prev_cpu <= ack_sync_cpu;
            wbd_ack_r    <= 1'b0;

            if (!cpu_busy) begin
                if (wbd_stb && !wbd_ack_r) begin
                    cpu_busy       <= 1'b1;
                    req_addr_hold  <= wbd_adr;
                    req_wdata_hold <= wbd_dat_o;
                    req_we_hold    <= wbd_we;
                    req_tog_cpu    <= ~req_tog_cpu;
                end
            end else begin
                if (ack_sync_cpu != ack_prev_cpu) begin
                    cpu_busy  <= 1'b0;
                    wbd_dat_r <= rdata_hold_fc;
                    wbd_ack_r <= 1'b1;
                end
            end
        end
    end

    assign wbd_ack   = wbd_ack_r;
    assign wbd_dat_i = wbd_dat_r;

    // FC domain 1-cycle XDATA execution (13.5625 MHz = 1 * Fc)
    assign fc_fire     = (req_sync_fc != req_prev_fc);
    assign xdata_wr_fc = fc_fire && req_we_hold;
    assign xdata_rd_fc = fc_fire && !req_we_hold;

    always_ff @(posedge clk_fc) begin
        if (!rst_n_fc) begin
            req_sync_fc   <= 1'b0;
            req_prev_fc   <= 1'b0;
            ack_tog_fc    <= 1'b0;
            rdata_hold_fc <= 8'h00;
        end else begin
            req_sync_fc <= req_tog_cpu;
            req_prev_fc <= req_sync_fc;
            if (fc_fire) begin
                if (!req_we_hold) begin
                    rdata_hold_fc <= xdata_rdata_fc;
                end
                ack_tog_fc <= ~ack_tog_fc;
            end
        end
    end

    // -------------------------------------------------------------------------
    // 4. R1-R4 ISO/IEC 14443-A Coprocessor (@ clk_fc = 13.5625 MHz)
    // -------------------------------------------------------------------------
    picc_coproc_top #(
        .FDT_ADVANCE (FDT_ADVANCE),
        .BASE_ADDR (BASE_ADDR)
    ) u_coproc (
        .clk         (clk_fc),
        .rst_n       (rst_n_fc),
        .afe_rx_in   (afe_rx_in),
        .afe_tx_out  (afe_tx_out),
        .afe_tx_en   (afe_tx_en),
        .xdata_addr  (req_addr_hold),
        .xdata_wr    (xdata_wr_fc),
        .xdata_rd    (xdata_rd_fc),
        .xdata_wdata (req_wdata_hold),
        .xdata_rdata (xdata_rdata_fc),
        .irq         (irq_fc)
    );

    // Expose live clk_fc XDATA bus for ILA / testbench observability
    assign xdata_addr_o  = req_addr_hold;
    assign xdata_wr_o    = xdata_wr_fc;
    assign xdata_rd_o    = xdata_rd_fc;
    assign xdata_wdata_o = req_wdata_hold;
    assign xdata_rdata_o = xdata_rdata_fc;
    assign irq_o         = irq_fc;

    // -------------------------------------------------------------------------
    // 5. Passive On-Chip Observability Latches (clk_fc domain -> Arty A7 LEDs)
    // -------------------------------------------------------------------------
    logic crc_lo_2f_seen;

    always_ff @(posedge clk_fc) begin
        if (!rst_n_fc) begin
            hw_id_ok       <= 1'b0;
            rx_seen        <= 1'b0;
            crc_lo_2f_seen <= 1'b0;
            crc_ok         <= 1'b0;
            tx_seen        <= 1'b0;
        end else begin
            if (xdata_rd_fc && (req_addr_hold == (BASE_ADDR + 16'h000F)) && (xdata_rdata_fc == 8'hA1)) begin
                hw_id_ok <= 1'b1;
            end
            if (xdata_rd_fc && (req_addr_hold == (BASE_ADDR + 16'h0004))) begin
                rx_seen <= 1'b1;
            end
            if (xdata_rd_fc && (req_addr_hold == (BASE_ADDR + 16'h000D))) begin
                crc_lo_2f_seen <= (xdata_rdata_fc == 8'h2F);
            end
            if (xdata_rd_fc && (req_addr_hold == (BASE_ADDR + 16'h000E)) && crc_lo_2f_seen && (xdata_rdata_fc == 8'h60)) begin
                crc_ok <= 1'b1;
            end
            if (afe_tx_en) begin
                tx_seen <= 1'b1;
            end
        end
    end

endmodule
