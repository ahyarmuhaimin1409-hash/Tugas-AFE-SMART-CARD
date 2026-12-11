// Synthesizable ISO/IEC 14443 Type-A TX Frame Encoder (YEKVO R2-D2)
// - Reference clock: 13.56 MHz (default BIT_CYCLES=128 -> ~105.9375 kbps, SUBCARRIER_DIV=16 -> 847.5 kHz)
// - Framing: SoF ('1') + N bytes (LSB-first + odd parity) + EoF (0 for 1 ETU)
// - Synchronous 1-cycle FIFO read prefetch aligned with fifo_sync.sv
module tx_encoder #(
    parameter int SUBCARRIER_DIV    = 16,
    parameter int BIT_CYCLES        = 128,
    parameter int LEN_WIDTH         = 6,
    parameter bit FAULT_EARLY_START = 1'b0
) (
    input  logic                 clk,
    input  logic                 rst_n,
    input  logic                 tx_arm,
    input  logic                 tx_abort,
    input  logic                 fdt_ready,
    input  logic [LEN_WIDTH-1:0] tx_byte_len,
    input  logic [7:0]           fifo_dout,
    input  logic                 fifo_empty,
    output logic                 fifo_rd_en,
    output logic                 tx_mod,
    output logic                 tx_active,
    output logic                 tx_done,
    output logic                 tx_underflow
);

    localparam int CYC_W = $clog2(BIT_CYCLES);
    localparam int SUB_W = $clog2(SUBCARRIER_DIV);
    localparam [CYC_W-1:0] LAST_CYC     = BIT_CYCLES - 1;
    localparam [CYC_W-1:0] PREFETCH_CYC = BIT_CYCLES - 2;
    localparam [CYC_W-1:0] HALF_CYC     = BIT_CYCLES / 2;
    localparam [SUB_W-1:0] SUB_HALF     = SUBCARRIER_DIV / 2;

    typedef enum logic [2:0] {
        ST_IDLE      = 3'd0,
        ST_ARMED     = 3'd1,
        ST_WAIT_FDT  = 3'd2,
        ST_SEND_SOF  = 3'd3,
        ST_SEND_DATA = 3'd4,
        ST_SEND_PAR  = 3'd5,
        ST_SEND_EOF  = 3'd6,
        ST_UNDERFLOW = 3'd7
    } state_t;

    state_t                 state, next_state;
    logic [CYC_W-1:0]       bit_cyc_cnt, next_bit_cyc;
    logic [2:0]             bit_idx;
    logic [7:0]             shift_reg;
    logic                   parity_bit;
    logic [LEN_WIDTH-1:0]   bytes_left;
    logic                   underflow_pending;

    logic                   next_cur_bit;
    logic                   next_half_bit;
    logic [SUB_W-1:0]       next_sub_phase;
    logic                   next_sub_clk;
    logic                   next_tx_mod;
    logic                   next_tx_active;

    logic                   tx_mod_reg;
    logic                   tx_active_reg;

    // Prefetch 1 cycle before LAST_CYC so synchronous fifo_sync.dout is stable at LAST_CYC
    always_comb begin
        fifo_rd_en = 1'b0;
        if (!tx_abort && (bit_cyc_cnt == PREFETCH_CYC)) begin
            if ((state == ST_SEND_SOF || state == ST_SEND_PAR) && (bytes_left != '0) && !fifo_empty) begin
                fifo_rd_en = 1'b1;
            end
        end
    end

    // Next-state and glitch-free next-cycle Manchester modulation logic
    always_comb begin
        next_state     = state;
        next_bit_cyc   = '0;
        next_cur_bit   = 1'b0;
        next_tx_active = 1'b0;

        if (tx_abort) begin
            next_state     = ST_IDLE;
            next_bit_cyc   = '0;
            next_cur_bit   = 1'b0;
            next_tx_active = 1'b0;
        end else begin
            case (state)
                ST_IDLE: begin
                    if (tx_arm) begin
                        next_state = ST_ARMED;
                    end
                end

                ST_ARMED: begin
                    next_state = ST_WAIT_FDT;
                end

                ST_WAIT_FDT: begin
                    if (fdt_ready) begin
                        next_state     = ST_SEND_SOF;
                        next_bit_cyc   = '0;
                        next_cur_bit   = 1'b1;
                        next_tx_active = 1'b1;
                    end
                end

                ST_SEND_SOF: begin
                    next_tx_active = 1'b1;
                    if (bit_cyc_cnt == LAST_CYC) begin
                        next_bit_cyc = '0;
                        if (bytes_left == '0) begin
                            next_state   = ST_SEND_EOF;
                            next_cur_bit = 1'b0;
                        end else if (underflow_pending) begin
                            next_state     = ST_UNDERFLOW;
                            next_cur_bit   = 1'b0;
                            next_tx_active = 1'b0;
                        end else begin
                            next_state   = ST_SEND_DATA;
                            next_cur_bit = fifo_dout[0];
                        end
                    end else begin
                        next_bit_cyc = bit_cyc_cnt + 1'b1;
                        next_cur_bit = 1'b1;
                    end
                end

                ST_SEND_DATA: begin
                    next_tx_active = 1'b1;
                    if (bit_cyc_cnt == LAST_CYC) begin
                        next_bit_cyc = '0;
                        if (bit_idx < 3'd7) begin
                            next_state   = ST_SEND_DATA;
                            next_cur_bit = shift_reg[1];
                        end else begin
                            next_state   = ST_SEND_PAR;
                            next_cur_bit = parity_bit;
                        end
                    end else begin
                        next_bit_cyc = bit_cyc_cnt + 1'b1;
                        next_cur_bit = shift_reg[0];
                    end
                end

                ST_SEND_PAR: begin
                    next_tx_active = 1'b1;
                    if (bit_cyc_cnt == LAST_CYC) begin
                        next_bit_cyc = '0;
                        if (bytes_left == '0) begin
                            next_state   = ST_SEND_EOF;
                            next_cur_bit = 1'b0;
                        end else if (underflow_pending) begin
                            next_state     = ST_UNDERFLOW;
                            next_cur_bit   = 1'b0;
                            next_tx_active = 1'b0;
                        end else begin
                            next_state   = ST_SEND_DATA;
                            next_cur_bit = fifo_dout[0];
                        end
                    end else begin
                        next_bit_cyc = bit_cyc_cnt + 1'b1;
                        next_cur_bit = parity_bit;
                    end
                end

                ST_SEND_EOF: begin
                    if (bit_cyc_cnt == LAST_CYC) begin
                        next_state     = ST_IDLE;
                        next_bit_cyc   = '0;
                        next_tx_active = 1'b0;
                    end else begin
                        next_bit_cyc   = bit_cyc_cnt + 1'b1;
                        next_tx_active = 1'b1;
                    end
                end

                ST_UNDERFLOW: begin
                    next_state     = ST_IDLE;
                    next_tx_active = 1'b0;
                end

                default: begin
                    next_state     = ST_IDLE;
                    next_tx_active = 1'b0;
                end
            endcase
        end

        next_half_bit  = (next_bit_cyc >= HALF_CYC);
        next_sub_phase = next_bit_cyc[SUB_W-1:0];
        next_sub_clk   = (next_sub_phase < SUB_HALF);

        if (next_state == ST_SEND_SOF || next_state == ST_SEND_DATA || next_state == ST_SEND_PAR) begin
            if (next_cur_bit) begin
                next_tx_mod = (!next_half_bit) ? next_sub_clk : 1'b0;
            end else begin
                next_tx_mod = (next_half_bit) ? next_sub_clk : 1'b0;
            end
        end else begin
            next_tx_mod = 1'b0;
        end
    end

    // Sequential registers with global fail-safe reset & abort
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state             <= ST_IDLE;
            bit_cyc_cnt       <= '0;
            bit_idx           <= 3'd0;
            shift_reg         <= 8'h00;
            parity_bit        <= 1'b0;
            bytes_left        <= '0;
            underflow_pending <= 1'b0;
            tx_mod_reg        <= 1'b0;
            tx_active_reg     <= 1'b0;
            tx_done           <= 1'b0;
            tx_underflow      <= 1'b0;
        end else if (tx_abort) begin
            state             <= ST_IDLE;
            bit_cyc_cnt       <= '0;
            bit_idx           <= 3'd0;
            shift_reg         <= 8'h00;
            parity_bit        <= 1'b0;
            bytes_left        <= '0;
            underflow_pending <= 1'b0;
            tx_mod_reg        <= 1'b0;
            tx_active_reg     <= 1'b0;
            tx_done           <= 1'b0;
        end else begin
            state         <= next_state;
            bit_cyc_cnt   <= next_bit_cyc;
            tx_mod_reg    <= next_tx_mod;
            tx_active_reg <= next_tx_active;
            tx_done       <= 1'b0;

            case (state)
                ST_IDLE: begin
                    underflow_pending <= 1'b0;
                    if (tx_arm) begin
                        bytes_left   <= tx_byte_len;
                        tx_underflow <= 1'b0;
                    end
                end

                ST_WAIT_FDT: begin
                    underflow_pending <= 1'b0;
                    bit_idx           <= 3'd0;
                end

                ST_SEND_SOF: begin
                    if (bit_cyc_cnt == PREFETCH_CYC) begin
                        underflow_pending <= (bytes_left != '0) && fifo_empty;
                    end
                    if (bit_cyc_cnt == LAST_CYC && bytes_left != '0 && !underflow_pending) begin
                        shift_reg  <= fifo_dout;
                        parity_bit <= ~(^fifo_dout);
                        bit_idx    <= 3'd0;
                        bytes_left <= bytes_left - 1'b1;
                    end
                end

                ST_SEND_DATA: begin
                    if (bit_cyc_cnt == LAST_CYC) begin
                        if (bit_idx < 3'd7) begin
                            shift_reg <= {1'b0, shift_reg[7:1]};
                            bit_idx   <= bit_idx + 1'b1;
                        end
                    end
                end

                ST_SEND_PAR: begin
                    if (bit_cyc_cnt == PREFETCH_CYC) begin
                        underflow_pending <= (bytes_left != '0) && fifo_empty;
                    end
                    if (bit_cyc_cnt == LAST_CYC && bytes_left != '0 && !underflow_pending) begin
                        shift_reg  <= fifo_dout;
                        parity_bit <= ~(^fifo_dout);
                        bit_idx    <= 3'd0;
                        bytes_left <= bytes_left - 1'b1;
                    end
                end

                ST_SEND_EOF: begin
                    if (bit_cyc_cnt == LAST_CYC) begin
                        tx_done <= 1'b1;
                    end
                end

                ST_UNDERFLOW: begin
                    tx_underflow      <= 1'b1;
                    underflow_pending <= 1'b0;
                end

                default: begin
                    underflow_pending <= 1'b0;
                end
            endcase
        end
    end

    // Deliberate fault hook (R2-D2 / G2 / D5): launches TX 1 cycle early when FAULT_EARLY_START=1
    assign tx_mod    = (FAULT_EARLY_START && !tx_abort && (state == ST_WAIT_FDT) && fdt_ready) ? 1'b1 : tx_mod_reg;
    assign tx_active = (FAULT_EARLY_START && !tx_abort && (state == ST_WAIT_FDT) && fdt_ready) ? 1'b1 : tx_active_reg;

endmodule
