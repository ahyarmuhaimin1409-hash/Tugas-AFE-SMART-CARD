# Kriteria pengujian
Rev04: detektor Rdis 4,7 kΩ, Cenv 33 pF, komparator Schmitt 0,8 ± 0,2 V. Sweep diberi pusat baru (RX07/08 = Vt 0,6/1,0 V, RX09/10 = Cenv 22/47 pF) dan ditambah RX25–30 (jeda masuk 2,0 µs pada sudut nominal, drive 0,55, noise 0,10, Ct 1,2, Cenv 47 pF, tanpa histeresis). Kolom Jeda_keluar_min_us mencatat jeda terpendek di RX_DATA; syarat antarmuka R1 ≥ 1,6 µs.

RX01–30: bandingkan waktu tiga pasangan tepi dengan tiga jendela acuan tetap, polaritas idle, jumlah tepi ekstra dan bit yang disampling. Lihat run.py, rx_sweep.csv, dan Excel. Kasus 15 adalah offset tetap; kasus 24 adalah jitter deterministik +1, −1, +1 µs. Empat fase dengan perbaikan RX20–23 diulang dengan kondisi lain nominal.

TX01–04: bandingkan gate terhadap REQ dan NOT RESET, identifikasi waktu penyimpangan pertama, lama ON saat RESET, stres beban, dan perbedaan RMS reader nominal versus kontrol OFF. Gunakan reader.csv untuk pemeriksaan beda arus. FD01–02 memeriksa respon AFE terhadap izin yang dijadwalkan dari referensi waktu ideal.

AC01–02: puncak dan dua tepi pita −3 dB berasal dari grid 12,5 kHz. STEP dan XR01 memeriksa resolusi dan ekuivalensi model. 27 °C, sumber dan parameter deterministik. Tegangan input RF 1 Vpk adalah tegangan di sumber reader, bukan terminal tag.

Perbandingan dengan dekoder R1 RTL sesungguhnya sudah dijalankan di ../uji_rtl (afe_ke_rtl.csv). Pemancar R2 RTL, integrasi 8051, PCB serta ILA belum dijalankan. Tanda tangan reviewer masih kosong.
