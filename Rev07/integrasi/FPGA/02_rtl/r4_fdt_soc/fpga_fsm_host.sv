// =============================================================================
// Module      : fpga_fsm_host
// Role        : Standalone FPGA MOVX Validation Harness (Firmware F1-F3 Mirror)
// Description : Drives picc_coproc_top strictly through the frozen 16-bit 8051
//               XDATA/MOVX bus contract (0x8000..0x800F from coproc_regs.h):
//                 1. Safe soft-reset + verify HW_ID_VER (0x800F) == 0xA1
//                 2. Enable RX_EN + SHORT_FRAME_EN (CTRL = 0x21, TX_EN = 0)
//                 3. Handle REQA (0x26) -> ATQA (04 00),
//                           ANTICOLL (93 20) -> UID+BCC (04 A2 B3 C4 D1),
//                           SELECT (93 70 ... 2F 60) -> HW CRC check -> SAK (08) + auto CRC-A
//                 4. Push TX bytes BEFORE setting CTRL.TX_EN/TX_CRC_EN + CMD.TX_ARM,
//                    then return CTRL.TX_EN = 0 after TX_DONE (exact F2 coproc.c order!)
// =============================================================================
`timescale 1ns/1ps

module fpga_fsm_host #(
    parameter logic [15:0] BASE_ADDR = 16'h8000
) (
    input  logic        clk,
    input  logic        rst_n,

    // Master connection to picc_coproc_top 16-bit XDATA/MOVX slave bus
    output logic [15:0] xdata_addr,
    output logic        xdata_wr,
    output logic        xdata_rd,
    output logic [7:0]  xdata_wdata,
    input  logic [7:0]  xdata_rdata,
    input  logic        irq,

    // Observable board status LEDs
    output logic        hw_id_ok,
    output logic        rx_seen,
    output logic        crc_ok,
    output logic        tx_seen
);

    // Frozen XDATA addresses (coproc_regs.h)
    localparam logic [15:0] REG_CTRL          = BASE_ADDR + 16'h0000;
    localparam logic [15:0] REG_CMD           = BASE_ADDR + 16'h0001;
    localparam logic [15:0] REG_STATUS_LIVE   = BASE_ADDR + 16'h0002;
    localparam logic [15:0] REG_STATUS_EVENT  = BASE_ADDR + 16'h0003;
    localparam logic [15:0] REG_RX_FIFO_DATA  = BASE_ADDR + 16'h0004;
    localparam logic [15:0] REG_TX_FIFO_DATA  = BASE_ADDR + 16'h0005;
    localparam logic [15:0] REG_RX_FIFO_COUNT = BASE_ADDR + 16'h0006;
    localparam logic [15:0] REG_TX_FRAME_CFG  = BASE_ADDR + 16'h0009;
    localparam logic [15:0] REG_IRQ_ENABLE    = BASE_ADDR + 16'h000A;
    localparam logic [15:0] REG_CRC_DATA_IN   = BASE_ADDR + 16'h000C;
    localparam logic [15:0] REG_CRC_LO        = BASE_ADDR + 16'h000D;
    localparam logic [15:0] REG_CRC_HI        = BASE_ADDR + 16'h000E;
    localparam logic [15:0] REG_HW_ID_VER     = BASE_ADDR + 16'h000F;

    typedef enum logic [4:0] {
        ST_SOFT_RST,
        ST_CHK_HW_ID,
        ST_INIT_IRQ,
        ST_INIT_RX,
        ST_WAIT_IRQ,
        ST_CLR_CRC,
        ST_READ_CNT,
        ST_POP_BYTE,
        ST_FEED_CRC,
        ST_CHK_CRC_LO,
        ST_CHK_CRC_HI,
        ST_CLR_RX_IRQ,
        ST_DISPATCH,
        ST_PUSH_ATQA_0,
        ST_PUSH_ATQA_1,
        ST_PUSH_UID_0,
        ST_PUSH_UID_1,
        ST_PUSH_UID_2,
        ST_PUSH_UID_3,
        ST_PUSH_UID_4,
        ST_PUSH_SAK,
        ST_SET_TX_CFG,
        ST_CFG_TX_CTRL,
        ST_ARM_TX_CMD,
        ST_POLL_TX_DONE,
        ST_CLR_TX_DONE,
        ST_RESTORE_RX
    } host_state_t;

    host_state_t state;

    logic [5:0] rx_cnt;
    logic [5:0] byte_idx;
    logic [7:0] first_byte;
    logic [7:0] cur_byte;
    logic       crc_lo_match;
    logic [5:0] tx_len_cfg;
    logic       tx_use_crc;

    // Combinational bus drive per state
    always_comb begin
        xdata_addr  = 16'h0000;
        xdata_wr    = 1'b0;
        xdata_rd    = 1'b0;
        xdata_wdata = 8'h00;

        case (state)
            ST_SOFT_RST:    begin xdata_wr = 1'b1; xdata_addr = REG_CMD;           xdata_wdata = 8'h80; end // SOFT_RESET
            ST_CHK_HW_ID:   begin xdata_rd = 1'b1; xdata_addr = REG_HW_ID_VER;     end                      // Expect 0xA1
            ST_INIT_IRQ:    begin xdata_wr = 1'b1; xdata_addr = REG_IRQ_ENABLE;    xdata_wdata = 8'h05; end // RX_DONE | PARITY_ERR
            ST_INIT_RX:     begin xdata_wr = 1'b1; xdata_addr = REG_CTRL;          xdata_wdata = 8'h21; end // SHORT_FRAME_EN | RX_EN (TX_EN=0)
            ST_CLR_CRC:     begin xdata_wr = 1'b1; xdata_addr = REG_CMD;           xdata_wdata = 8'h10; end // CRC_INIT
            ST_READ_CNT:    begin xdata_rd = 1'b1; xdata_addr = REG_RX_FIFO_COUNT; end
            ST_POP_BYTE:    begin xdata_rd = 1'b1; xdata_addr = REG_RX_FIFO_DATA;  end
            ST_FEED_CRC:    begin xdata_wr = 1'b1; xdata_addr = REG_CRC_DATA_IN;   xdata_wdata = cur_byte; end
            ST_CHK_CRC_LO:  begin xdata_rd = 1'b1; xdata_addr = REG_CRC_LO;        end
            ST_CHK_CRC_HI:  begin xdata_rd = 1'b1; xdata_addr = REG_CRC_HI;        end
            ST_CLR_RX_IRQ:  begin xdata_wr = 1'b1; xdata_addr = REG_STATUS_EVENT;  xdata_wdata = 8'h01; end // W1C RX_DONE
            ST_PUSH_ATQA_0: begin xdata_wr = 1'b1; xdata_addr = REG_TX_FIFO_DATA;  xdata_wdata = 8'h04; end
            ST_PUSH_ATQA_1: begin xdata_wr = 1'b1; xdata_addr = REG_TX_FIFO_DATA;  xdata_wdata = 8'h00; end
            ST_PUSH_UID_0:  begin xdata_wr = 1'b1; xdata_addr = REG_TX_FIFO_DATA;  xdata_wdata = 8'h04; end
            ST_PUSH_UID_1:  begin xdata_wr = 1'b1; xdata_addr = REG_TX_FIFO_DATA;  xdata_wdata = 8'hA2; end
            ST_PUSH_UID_2:  begin xdata_wr = 1'b1; xdata_addr = REG_TX_FIFO_DATA;  xdata_wdata = 8'hB3; end
            ST_PUSH_UID_3:  begin xdata_wr = 1'b1; xdata_addr = REG_TX_FIFO_DATA;  xdata_wdata = 8'hC4; end
            ST_PUSH_UID_4:  begin xdata_wr = 1'b1; xdata_addr = REG_TX_FIFO_DATA;  xdata_wdata = 8'hD1; end
            ST_PUSH_SAK:    begin xdata_wr = 1'b1; xdata_addr = REG_TX_FIFO_DATA;  xdata_wdata = 8'h08; end
            ST_SET_TX_CFG:  begin xdata_wr = 1'b1; xdata_addr = REG_TX_FRAME_CFG;  xdata_wdata = {2'b00, tx_len_cfg}; end
            ST_CFG_TX_CTRL: begin
                xdata_wr    = 1'b1;
                xdata_addr  = REG_CTRL;
                // Keep SHORT_FRAME_EN | RX_EN, set TX_EN=1, and TX_CRC_EN when SAK
                xdata_wdata = tx_use_crc ? 8'h27 : 8'h23;
            end
            ST_ARM_TX_CMD:  begin xdata_wr = 1'b1; xdata_addr = REG_CMD;           xdata_wdata = 8'h01; end // TX_ARM
            ST_POLL_TX_DONE:begin xdata_rd = 1'b1; xdata_addr = REG_STATUS_EVENT;  end
            ST_CLR_TX_DONE: begin xdata_wr = 1'b1; xdata_addr = REG_STATUS_EVENT;  xdata_wdata = 8'h02; end // W1C TX_DONE
            ST_RESTORE_RX:  begin xdata_wr = 1'b1; xdata_addr = REG_CTRL;          xdata_wdata = 8'h21; end // Return TX_EN=0 fail-safe
            default: ;
        endcase
    end

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            state        <= ST_SOFT_RST;
            rx_cnt       <= 6'd0;
            byte_idx     <= 6'd0;
            first_byte   <= 8'h00;
            cur_byte     <= 8'h00;
            crc_lo_match <= 1'b0;
            tx_len_cfg   <= 6'd0;
            tx_use_crc   <= 1'b0;
            hw_id_ok     <= 1'b0;
            rx_seen      <= 1'b0;
            crc_ok       <= 1'b0;
            tx_seen      <= 1'b0;
        end else begin
            case (state)
                ST_SOFT_RST:  state <= ST_CHK_HW_ID;

                ST_CHK_HW_ID: begin
                    hw_id_ok <= (xdata_rdata == 8'hA1);
                    state    <= ST_INIT_IRQ;
                end

                ST_INIT_IRQ:  state <= ST_INIT_RX;
                ST_INIT_RX:   state <= ST_WAIT_IRQ;

                ST_WAIT_IRQ: begin
                    if (irq) begin
                        state <= ST_CLR_CRC;
                    end
                end

                ST_CLR_CRC:   state <= ST_READ_CNT;

                ST_READ_CNT: begin
                    rx_cnt   <= xdata_rdata[5:0];
                    byte_idx <= 6'd0;
                    if (xdata_rdata[5:0] == 6'd0) begin
                        state <= ST_CLR_RX_IRQ;
                    end else begin
                        state <= ST_POP_BYTE;
                    end
                end

                ST_POP_BYTE: begin
                    cur_byte <= xdata_rdata;
                    if (byte_idx == 6'd0) begin
                        first_byte <= xdata_rdata;
                    end
                    // For 9-byte SELECT frame, feed first 7 bytes into standalone R3 CRC-A
                    if ((rx_cnt == 6'd9) && (byte_idx < 6'd7)) begin
                        state <= ST_FEED_CRC;
                    end else if ((byte_idx + 6'd1) >= rx_cnt) begin
                        state <= (rx_cnt == 6'd9) ? ST_CHK_CRC_LO : ST_CLR_RX_IRQ;
                    end else begin
                        byte_idx <= byte_idx + 6'd1;
                    end
                end

                ST_FEED_CRC: begin
                    byte_idx <= byte_idx + 6'd1;
                    state    <= ST_POP_BYTE;
                end

                ST_CHK_CRC_LO: begin
                    crc_lo_match <= (xdata_rdata == 8'h2F);
                    state        <= ST_CHK_CRC_HI;
                end

                ST_CHK_CRC_HI: begin
                    if (crc_lo_match && (xdata_rdata == 8'h60)) begin
                        crc_ok <= 1'b1;
                    end
                    state <= ST_CLR_RX_IRQ;
                end

                ST_CLR_RX_IRQ: begin
                    rx_seen <= 1'b1;
                    state   <= ST_DISPATCH;
                end

                ST_DISPATCH: begin
                    if (rx_cnt == 6'd1 && first_byte == 8'h26) begin
                        tx_len_cfg <= 6'd2;
                        tx_use_crc <= 1'b0;
                        state      <= ST_PUSH_ATQA_0;
                    end else if (rx_cnt == 6'd2 && first_byte == 8'h93) begin
                        tx_len_cfg <= 6'd5;
                        tx_use_crc <= 1'b0;
                        state      <= ST_PUSH_UID_0;
                    end else if (rx_cnt == 6'd9 && first_byte == 8'h93) begin
                        tx_len_cfg <= 6'd1;
                        tx_use_crc <= 1'b1;
                        state      <= ST_PUSH_SAK;
                    end else begin
                        state      <= ST_WAIT_IRQ;
                    end
                end

                ST_PUSH_ATQA_0: state <= ST_PUSH_ATQA_1;
                ST_PUSH_ATQA_1: state <= ST_SET_TX_CFG;

                ST_PUSH_UID_0:  state <= ST_PUSH_UID_1;
                ST_PUSH_UID_1:  state <= ST_PUSH_UID_2;
                ST_PUSH_UID_2:  state <= ST_PUSH_UID_3;
                ST_PUSH_UID_3:  state <= ST_PUSH_UID_4;
                ST_PUSH_UID_4:  state <= ST_SET_TX_CFG;

                ST_PUSH_SAK:    state <= ST_SET_TX_CFG;

                ST_SET_TX_CFG:  state <= ST_CFG_TX_CTRL;
                ST_CFG_TX_CTRL: state <= ST_ARM_TX_CMD;
                ST_ARM_TX_CMD:  state <= ST_POLL_TX_DONE;

                ST_POLL_TX_DONE: begin
                    if (xdata_rdata[1]) begin
                        tx_seen <= 1'b1;
                        state   <= ST_CLR_TX_DONE;
                    end
                end

                ST_CLR_TX_DONE: state <= ST_RESTORE_RX;
                ST_RESTORE_RX:  state <= ST_WAIT_IRQ;

                default: state <= ST_WAIT_IRQ;
            endcase
        end
    end

endmodule
