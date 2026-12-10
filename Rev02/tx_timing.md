# A3-D3 · EOF lokal hingga arus beban

FRAME2 dikenali sebagai 1001. Marker sync 5,650 µs; EOF lokal terbit setelah akhir empat slot pada 52,850 µs. Scheduler perilaku 100 MHz menghitung izin dari event ini, lalu SPICE mengukur gate dan crossing |Iload| >1 mA. Target EOF + N/fc. Untuk N=1172, target 139,2807 µs dan crossing 139,2901 µs; N=1236 memberi 144,0004 dan 144,0102 µs. Toleransi latihan ±50 ns. Injeksi ±0,6 µs terdeteksi; reset yang ditahan memblokir gate dan arus. EOF lokal berasal dari panjang frame latihan. Sinkronisasi lintas domain, scheduler R2 aktual dan EOF protokol masih terbuka.

Bukti: hasil/tx_afe_timing.csv; regression.py

Tindak lanjut: R2/R4 mengganti scheduler model dengan DUT dan mencatat timestamp boundary yang sama.
