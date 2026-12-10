# A2-D1 · Simbol downlink dan keadaan awal

Satu ETU = 128/fc = 9,43953 µs. Dalam model ini, bit 1 memberi jeda di tengah, 0 setelah 0 memberi jeda di awal, dan 0 setelah 1 tidak memberi jeda. Diagram waktu satu simbol: awal slot → setengah ETU → akhir slot. Idle RX tinggi. Tabel frames.csv mencatat 10 pola, bit sebelumnya, offset, waktu semua jeda dan hasil decoder. Satu jeda penanda lokal mendahului empat simbol. Decoder memperoleh penanda dari tepi turun setelah idle dan hanya menerima riwayat awal serta panjang data. Format latihan ini belum meliputi SOF/EOF protokol penuh.

Bukti: hasil/frames.csv; rf_oracle.py

Tindak lanjut: R1 menetapkan framing tim, parity, CRC dan cara memperoleh riwayat awal.

Daftar slot manual terdapat di symbols_reference.csv; kolom terakhir menghitung posisi jeda dalam setengah ETU relatif terhadap batas awal data. check_symbols.py membandingkan tepi turun dan naik transient dengan tabel ini. Lihat hasil/symbol_edges.csv.
