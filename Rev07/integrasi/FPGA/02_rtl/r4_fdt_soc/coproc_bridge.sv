// =============================================================================
// Module      : coproc_bridge
// Role        : R4 - 8051 XDATA/MOVX Peripheral Bus Bridge & Register Bank
// Description : Implements the frozen 16-byte XDATA contract from Firmware F2
//               (coproc_regs.h, default BASE_ADDR = 16'h8000, window 0x8000..0x800F):
//                 0x00 CTRL (RW, rst 0x00: TX_EN=0 fail-safe)
//                 0x01 CMD (WO, self-clear strobes: TX_ARM/ABORT/FLUSH/CRC_INIT/SOFT_RST)
//                 0x02 STATUS_LIVE (RO, rst 0x14 = TX_EMPTY|RX_EMPTY)
//                 0x03 STATUS_EVENT (W1C, atomic HW-wins-over-SW)
//                 0x04 RX_FIFO_DATA (RO, FWFT auto-pop, sets RX_UDF if empty)
//                 0x05 TX_FIFO_DATA (WO, auto-push, sets TX_OVF if full)
//                 0x06 RX_FIFO_COUNT (RO, [5:0]=0..32)
//                 0x07 TX_FIFO_COUNT (RO, [5:0]=0..32)
//                 0x08 RX_FRAME_INFO (RO: [0] LAST_BIT, [1] SHORT_FRAME, [4:2] LAST_BITS)
//                 0x09 TX_FRAME_CFG (RW: [5:0] frame length)
//                 0x0A IRQ_ENABLE (RW: [7:0] 1:1 mask with STATUS_EVENT)
//                 0x0B FDT_STATUS (RO: [0] ARMED, [1] WINDOW_OPEN, [2] CLASS_1236, [3] EXPIRED)
//                 0x0C CRC_DATA_IN (WO: shifts byte LSB-first into standalone R3 CRC-A)
//                 0x0D CRC_LO (RO, rst 0x63)
//                 0x0E CRC_HI (RO, rst 0x63)
//                 0x0F HW_ID_VER (RO, constant 0xA1)
// =============================================================================
`timescale 1ns/1ps

module coproc_bridge #(
    parameter logic [15:0] BASE_ADDR = 16'h8000
) (
    input  logic        clk,
    input  logic        rst_n,

    // 8051 XDATA / MOVX Slave Bus (16-bit address, 8-bit data)
    input  logic [15:0] xdata_addr,
    input  logic        xdata_wr,
    input  logic        xdata_rd,
    input  logic [7:0]  xdata_wdata,
    output logic [7:0]  xdata_rdata,
    output logic        irq,

    // Control outputs to datapath
    output logic        rx_en,
    output logic        tx_en,
    output logic        tx_crc_append,
    output logic        rx_crc_en,
    output logic        fdt_bypass,
    output logic        short_frame_en,
    output logic        tx_arm,
    output logic        tx_abort_strobe,
    output logic        rx_fifo_flush,
    output logic        tx_fifo_flush,
    output logic        crc_clr_strobe,
    output logic        soft_reset_strobe,
    output logic [5:0]  tx_frame_len,

    // RX FIFO pop & status
    input  logic [7:0]  rx_fifo_rdata,
    input  logic [5:0]  rx_fifo_count,
    input  logic        rx_fifo_empty,
    input  logic        rx_fifo_full,
    output logic        rx_fifo_rd_en,
    input  logic        rx_is_short,
    input  logic [3:0]  rx_last_bits,

    // TX FIFO push & status
    output logic        tx_fifo_wr_en,
    output logic [7:0]  tx_fifo_wdata,
    input  logic [5:0]  tx_fifo_count,
    input  logic        tx_fifo_empty,
    input  logic        tx_fifo_full,

    // Standalone R3 CRC-A interface
    output logic        crc_byte_valid,
    output logic [7:0]  crc_byte_in,
    input  logic [7:0]  crc_low,
    input  logic [7:0]  crc_high,

    // Hardware event pulses (W1C) & live status
    input  logic        rx_done_pulse,
    input  logic        tx_done_pulse,
    input  logic        rx_parity_err_pulse,
    input  logic        rx_crc_err_pulse,
    input  logic        rx_fifo_ovf_pulse,
    input  logic        fdt_late_err_pulse,
    input  logic        rx_active,
    input  logic        tx_active,

    // FDT status
    input  logic        fdt_armed,
    input  logic        fdt_permit,
    input  logic        last_rx_bit,
    input  logic        fdt_expired
);

    // Frozen register offsets (coproc_regs.h)
    localparam logic [3:0] OFF_CTRL          = 4'h0;
    localparam logic [3:0] OFF_CMD           = 4'h1;
    localparam logic [3:0] OFF_STATUS_LIVE   = 4'h2;
    localparam logic [3:0] OFF_STATUS_EVENT  = 4'h3;
    localparam logic [3:0] OFF_RX_FIFO_DATA  = 4'h4;
    localparam logic [3:0] OFF_TX_FIFO_DATA  = 4'h5;
    localparam logic [3:0] OFF_RX_FIFO_COUNT = 4'h6;
    localparam logic [3:0] OFF_TX_FIFO_COUNT = 4'h7;
    localparam logic [3:0] OFF_RX_FRAME_INFO = 4'h8;
    localparam logic [3:0] OFF_TX_FRAME_CFG  = 4'h9;
    localparam logic [3:0] OFF_IRQ_ENABLE    = 4'hA;
    localparam logic [3:0] OFF_FDT_STATUS    = 4'hB;
    localparam logic [3:0] OFF_CRC_DATA_IN   = 4'hC;
    localparam logic [3:0] OFF_CRC_LO        = 4'hD;
    localparam logic [3:0] OFF_CRC_HI        = 4'hE;
    localparam logic [3:0] OFF_HW_ID_VER     = 4'hF;

    localparam logic [7:0] HW_ID_VER_CONST   = 8'hA1;

    // 16-byte XDATA window decode (default 0x8000..0x800F)
    logic       addr_hit;
    logic [3:0] reg_off;
    logic       wr_hit;
    logic       rd_hit;

    assign addr_hit = (xdata_addr[15:4] == BASE_ADDR[15:4]);
    assign reg_off  = xdata_addr[3:0];
    assign wr_hit   = addr_hit && xdata_wr;
    assign rd_hit   = addr_hit && xdata_rd;

    // Registers
    logic [7:0] ctrl_reg;          // Reset 0x00 (TX_EN=0 fail-safe)
    logic [7:0] status_event_reg;  // Reset 0x00 (W1C)
    logic [7:0] tx_frame_cfg_reg;  // Reset 0x00 ([5:0])
    logic [7:0] irq_enable_reg;    // Reset 0x00
    logic       tx_armed_reg;      // Latched by CMD.TX_ARM

    // Control bit mapping
    assign rx_en          = ctrl_reg[0];
    assign tx_en          = ctrl_reg[1];
    assign tx_crc_append  = ctrl_reg[2];
    assign rx_crc_en      = ctrl_reg[3];
    assign fdt_bypass     = ctrl_reg[4];
    assign short_frame_en = ctrl_reg[5];
    assign tx_arm         = tx_armed_reg;

    // Immediate 1-cycle combinational command strobes (zero-bubble MOVX semantics)
    logic cmd_wr_hit;
    assign cmd_wr_hit        = wr_hit && (reg_off == OFF_CMD);
    assign soft_reset_strobe = cmd_wr_hit && xdata_wdata[7];
    assign tx_frame_len      = tx_frame_cfg_reg[5:0];
    assign tx_abort_strobe   = cmd_wr_hit && (xdata_wdata[1] || xdata_wdata[7]);
    assign rx_fifo_flush     = cmd_wr_hit && (xdata_wdata[2] || xdata_wdata[7]);
    assign tx_fifo_flush     = cmd_wr_hit && (xdata_wdata[3] || xdata_wdata[7]);
    assign crc_clr_strobe    = cmd_wr_hit && (xdata_wdata[4] || xdata_wdata[7]);

    // Live status & metadata composition
    logic       core_busy;
    logic [7:0] status_live_bus;
    logic [2:0] last_bits_enc;
    logic [7:0] rx_frame_info_bus;
    logic [7:0] fdt_status_bus;

    // Match Firmware F2 rtl_bridge_ref_tb.sv: BUSY reflects active TX core so
    // coproc_rx_wait_frame() poll timeout during a long 9-byte SELECT RX frame
    // does not falsely abort active RX (RX_ACTIVE is reported separately on bit 6).
    assign core_busy = tx_active;
    assign status_live_bus = {
        fdt_permit,      // [7] FDT_READY
        rx_active,       // [6] RX_ACTIVE
        rx_fifo_full,    // [5] RX_FULL
        rx_fifo_empty,   // [4] RX_EMPTY (1 at reset)
        tx_fifo_full,    // [3] TX_FULL
        tx_fifo_empty,   // [2] TX_EMPTY (1 at reset)
        tx_active,       // [1] TX_ACTIVE
        core_busy        // [0] BUSY
    }; // Reset value = 8'h14

    assign last_bits_enc     = (rx_last_bits == 4'd8) ? 3'd0 : rx_last_bits[2:0];
    assign rx_frame_info_bus = {3'b000, last_bits_enc, rx_is_short, last_rx_bit};
    assign fdt_status_bus    = {4'b0000, fdt_expired, last_rx_bit, fdt_permit, fdt_armed};

    // Interrupt output (1:1 mask with STATUS_EVENT)
    assign irq = |(status_event_reg & irq_enable_reg);

    // Combinational XDATA read mux (zero wait-state MOVX A, @DPTR)
    always_comb begin
        xdata_rdata = 8'hFF;
        if (addr_hit) begin
            case (reg_off)
                OFF_CTRL:          xdata_rdata = ctrl_reg;
                OFF_CMD:           xdata_rdata = 8'h00; // WO
                OFF_STATUS_LIVE:   xdata_rdata = status_live_bus;
                OFF_STATUS_EVENT:  xdata_rdata = status_event_reg;
                OFF_RX_FIFO_DATA:  xdata_rdata = rx_fifo_empty ? 8'h00 : rx_fifo_rdata;
                OFF_TX_FIFO_DATA:  xdata_rdata = 8'h00; // WO
                OFF_RX_FIFO_COUNT: xdata_rdata = {2'b00, rx_fifo_count};
                OFF_TX_FIFO_COUNT: xdata_rdata = {2'b00, tx_fifo_count};
                OFF_RX_FRAME_INFO: xdata_rdata = rx_frame_info_bus;
                OFF_TX_FRAME_CFG:  xdata_rdata = tx_frame_cfg_reg;
                OFF_IRQ_ENABLE:    xdata_rdata = irq_enable_reg;
                OFF_FDT_STATUS:    xdata_rdata = fdt_status_bus;
                OFF_CRC_DATA_IN:   xdata_rdata = 8'h00; // WO
                OFF_CRC_LO:        xdata_rdata = crc_low;
                OFF_CRC_HI:        xdata_rdata = crc_high;
                OFF_HW_ID_VER:     xdata_rdata = HW_ID_VER_CONST;
                default:           xdata_rdata = 8'hFF;
            endcase
        end
    end

    // Single-cycle FIFO & standalone CRC-A strobes
    assign rx_fifo_rd_en  = rd_hit && (reg_off == OFF_RX_FIFO_DATA);
    assign tx_fifo_wr_en  = wr_hit && (reg_off == OFF_TX_FIFO_DATA);
    assign tx_fifo_wdata  = xdata_wdata;
    assign crc_byte_valid = wr_hit && (reg_off == OFF_CRC_DATA_IN);
    assign crc_byte_in    = xdata_wdata;

    // Immediate zero-cycle bus fault detection + hardware event pulses
    logic       tx_ovf_now;
    logic       rx_udf_now;
    logic [7:0] hw_events;
    logic [7:0] sw_w1c_mask;

    assign tx_ovf_now = wr_hit && (reg_off == OFF_TX_FIFO_DATA) && tx_fifo_full;
    assign rx_udf_now = rd_hit && (reg_off == OFF_RX_FIFO_DATA) && rx_fifo_empty;

    assign hw_events = {
        rx_udf_now,           // [7] RX_UDF
        fdt_late_err_pulse,   // [6] FDT_LATE
        tx_ovf_now,           // [5] TX_OVF
        rx_fifo_ovf_pulse,    // [4] RX_OVF
        rx_crc_err_pulse,     // [3] CRC_ERR
        rx_parity_err_pulse,  // [2] PARITY_ERR
        tx_done_pulse,        // [1] TX_DONE
        rx_done_pulse         // [0] RX_DONE
    };

    assign sw_w1c_mask = soft_reset_strobe ? 8'hFF :
                         (wr_hit && (reg_off == OFF_STATUS_EVENT)) ? xdata_wdata : 8'h00;

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            ctrl_reg         <= 8'h00; // Safe state: TX_EN = 0, RX_EN = 0
            status_event_reg <= 8'h00;
            tx_frame_cfg_reg <= 8'h00;
            irq_enable_reg   <= 8'h00;
            tx_armed_reg     <= 1'b0;
        end else begin
            // Auto-clear latched TX_ARM once TX launches or FDT expires
            if (tx_active || fdt_late_err_pulse) begin
                tx_armed_reg <= 1'b0;
            end

            // Register writes
            if (wr_hit) begin
                case (reg_off)
                    OFF_CTRL: begin
                        ctrl_reg <= xdata_wdata;
                    end
                    OFF_CMD: begin
                        if (xdata_wdata[7]) begin
                            // SOFT_RESET: reset CTRL=0, TX_FRAME_CFG=0, disarm TX
                            ctrl_reg         <= 8'h00;
                            tx_frame_cfg_reg <= 8'h00;
                            tx_armed_reg     <= 1'b0;
                        end else begin
                            if (xdata_wdata[1]) begin
                                tx_armed_reg <= 1'b0; // TX_ABORT
                            end else if (xdata_wdata[0] && !tx_fifo_empty) begin
                                tx_armed_reg <= 1'b1; // TX_ARM
                            end
                        end
                    end
                    OFF_TX_FRAME_CFG: begin
                        tx_frame_cfg_reg <= {2'b00, xdata_wdata[5:0]};
                    end
                    OFF_IRQ_ENABLE: begin
                        irq_enable_reg <= xdata_wdata;
                    end
                    default: ;
                endcase
            end

            // Atomic W1C: concurrent HW events have priority over SW W1C clear
            status_event_reg <= (status_event_reg & ~sw_w1c_mask) | hw_events;
        end
    end

endmodule
