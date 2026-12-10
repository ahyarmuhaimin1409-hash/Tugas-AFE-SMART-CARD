# Kriteria pengujian
RX01–24: bandingkan waktu tiga pasangan tepi dengan tiga jendela acuan tetap, polaritas idle, jumlah tepi ekstra dan bit yang disampling. Lihat run.py, rx_sweep.csv, dan Excel. Kasus 15 adalah offset tetap; kasus 24 adalah jitter deterministik +1, −1, +1 µs. Empat fase dengan perbaikan RX20–23 diulang dengan kondisi lain nominal.

TX01–04: bandingkan gate terhadap REQ dan NOT RESET, identifikasi waktu penyimpangan pertama, lama ON saat RESET, stres beban, dan perbedaan RMS reader nominal versus kontrol OFF. Gunakan reader.csv untuk pemeriksaan beda arus. FD01–02 memeriksa respon AFE terhadap izin yang dijadwalkan dari referensi waktu ideal.

AC01–02: puncak dan dua tepi pita −3 dB berasal dari grid 12,5 kHz. STEP dan XR01 memeriksa resolusi dan ekuivalensi model. 27 °C, sumber dan parameter deterministik. Tegangan input RF 1 Vpk adalah tegangan di sumber reader, bukan terminal tag.

Perbandingan dengan dekoder dan pemancar RTL sesungguhnya, integrasi 8051, PCB serta ILA belum dijalankan. Tanda tangan reviewer masih kosong.
