# A2-D2 · Crossing komparator dan uji gabungan

Untuk Cenv 47 pF, τ = 10 kΩ × 47 pF = 470 ns. Dengan Vawal 3,263 V dan ambang turun 0,32 V, pelepasan ideal memberi τ ln(Vawal/Vambang) ≈ 1,09 µs. RX22 menghasilkan hingga 1,165 µs. Penyearahan sisa RF dan fase carrier menggeser crossing. Ambang naik 0,48 V memerlukan pengisian ulang melalui dioda. Ripple diukur sebagai maks–min ENV pada 7–8 µs.

Matriks 4 fase × 2 noise × 2 drive × 2 Cenv × 2 Ct: 56/64 memenuhi urutan serta jendela keenam tepi. Pada kasus yang lolos, maksimum turun 1.767,6 ns dan naik 288,3 ns. Noise berupa sinus 2 MHz pada sense. Rentang ini hanya untuk titik diskret yang dijalankan.

Bukti: hasil/rx_sweep.csv dan direktori hasil/decks

Tindak lanjut: A2 memeriksa pengaruh noise aktual dan toleransi komponen.
