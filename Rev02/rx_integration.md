# A2-D3 · Akuisisi dan titik perbedaan pertama

Sepuluh pola memakai offset penanda 4,00–6,07 µs. Oracle membaca hasil dua FF pada grid 10 ns. Semua kata cocok dengan daftar kata uji. FRAME2 memberi simbol 1,0,0,1 pada 20,36; 29,80; 39,24; 48,68 µs. Kesalahan ambang dapat terlihat di raw sebelum sinkronisasi; kesalahan sampling dapat muncul di sync atau symbol saat raw tetap benar. Kolom first_divergence_us pada sweep merujuk titik pertama yang melanggar checker, atau waktu tepi yang diharapkan bila trace habis.

Bukti: hasil/frames.csv; hasil/rx_symbol_trace.csv; hasil/rx_sweep.csv

Tindak lanjut: R1 menghubungkan DUT dan membandingkan raw, sync, symbol, valid/error.
