// Penerima referensi untuk empat simbol dengan awal slot yang diketahui.
// 100 MHz; durasi slot dibulatkan menjadi 944 siklus untuk vektor pendek.
module afe_reference(input logic clk, clear, start_word, rx_data, req, tx_reset,
    output logic tx_mod, rx_sync, valid, symbol_error, data_bit);
    logic meta, active, first_pause, prev_zero;
    logic [9:0] age;
    logic [1:0] slot;
    assign tx_mod = req & ~tx_reset;
    always_ff @(posedge clk) begin
        if (clear) begin
            meta <= 0; rx_sync <= 0; valid <= 0; symbol_error <= 0;
            data_bit <= 0; active <= 0; age <= 0; slot <= 0;
            first_pause <= 0; prev_zero <= 1;
        end else begin
            meta <= rx_data; rx_sync <= meta; valid <= 0;
            if (start_word) begin
                active <= 1; age <= 1; slot <= 0; prev_zero <= 1;
            end else if (active) begin
                if (age == 160) first_pause <= ~rx_sync;
                if (age == 632) begin
                    valid <= 1;
                    data_bit <= ~rx_sync && !first_pause;
                    symbol_error <= !( (~rx_sync && !first_pause) ||
                                        (rx_sync && first_pause == prev_zero) );
                    prev_zero <= rx_sync && first_pause == prev_zero;
                end
                if (age == 943) begin
                    age <= 0; slot <= slot + 1'b1;
                    if (slot == 3) active <= 0;
                end else age <= age + 1'b1;
            end
        end
    end
endmodule
