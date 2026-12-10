# A1-D3 · Anggaran propagasi RX

Gabungan drive 0,55 Vpk, Ct ×1,2, Cenv 47 pF, fase 180°, tanpa noise tambahan memberi enam tepi. Delay maksimum RX terhadap awal jeda 459,9 ns dan terhadap akhir jeda 181,4 ns. Jeda pertama mulai 8,7198 µs; sync turun 9,20 µs: total sekitar 480 ns. Fase sampling dan dua register menambah sekitar 20–30 ns pada model replay ini. Amplitudo lebih rendah bisa membuat envelope melintasi ambang bawah lebih awal. Balik polaritas akan membuat idle salah; clipping 0,25 V menahan sense di bawah ambang naik.

Bukti: hasil/trace_combined.csv; hasil/rx_sweep.csv

Tindak lanjut: R4 menyamakan sampling dengan R1 aktual.
