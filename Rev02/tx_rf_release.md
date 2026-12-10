# A3-D5 · Regresi polaritas, fase dan sakelar

Empat fault: inversi, reset bypass, sakelar terbuka dengan gate tetap benar, dan pergeseran setengah siklus. Setiap fault dijalankan baseline → injeksi → repair pada dua fase subcarrier (0,01 dan 3,15 rad), dengan reset pada 7–8 µs dan mulai 20 µs. Seluruh delapan urutan menghasilkan PASS–FAIL–PASS. Reset bypass fase 0,01 rad pertama kali menyimpang di 7,5382 µs. Ukuran durasi reset pada laporan lama adalah jumlah interval ON. Untuk open switch, checker membandingkan arus dan tegangan RF saat gate diminta ON.

Bukti: hasil/rf_fault_log.csv; regression.py

Tindak lanjut: R2 mengulang fault pada RTL dan driver tim.
