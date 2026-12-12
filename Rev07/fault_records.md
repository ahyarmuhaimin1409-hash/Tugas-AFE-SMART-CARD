# Catatan diagnosis

| Gangguan | Pengamatan | Keputusan |
|---|---|---|
| Medan lemah gabungan | Rev06 tidak menghasilkan pulsa. Referensi yang mengikuti ENV memulihkan tiga pulsa, minimum 2,001 µs di Rev07. | Lulus kriteria RX internal. Puncak arus positif saat ON sekitar 0,997 mA di skenario ini. Jangan mengklaim ambang 1 mA tercapai untuk kondisi ini. |
| Medan kuat | Rev06 mencapai 13,77 V RF. Rev07 dengan model D4/D5 mencapai 5,98 V. | Lulus model, rating dan kapasitansi komponen fisik OPEN. |
| C2 1 nF | Tiga jeda hilang. | Kontrol negatif berhasil terdeteksi. |
| EOF R1 | Simbol terakhir pada input REQA lama tidak menghasilkan 26 dengan flag 7 bit. R1 terintegrasi memisahkan bit nol EOF dari payload. | 0/30 menjadi 30/30 pada set uji Rev07, perlu adopsi oleh tim. |
| RX base31 | Decoder menghasilkan 011010. Dua jendela kosong dan dua observasi ekstra. | Ditolak meskipun bit sesuai. |
| F1 | Ct +15% dan drive 0,55 Vpk menurunkan puncak RF sekitar 2,18 menjadi 1,29 V. | Tidak gagal pada pola latihan. Tidak dihitung sebagai fault yang berhasil dipaksakan. |
| F1 tambahan | Tetap Ct +15%, ubah drive menjadi 0,25 Vpk. Penanda hilang. Pada Rdis 4,7 kΩ, Vt 0,29 V dan Vh 0,065 V, penanda kembali. Pada 0,20 Vpk keduanya gagal. | Kandidat ambang rendah hanya untuk uji batas. Belum diuji terhadap seluruh noise dan fase. |
| F2 | Cenv 100 pF pada fase 180° menimbulkan kegagalan. Mengganti Rdis menjadi 4,7 kΩ dengan Cenv tetap 100 pF memulihkan frame. | PASS–FAIL–PASS pada ambang contoh. |
| F3 | Izin satu tick lebih awal atau terlambat terdeteksi. Saat reset bypass, gate tetap mencapai sekitar 3,29 V. | Reset aktif dengan proteksi menghambat gate. Lihat timing_budget.csv untuk tiap posisi EOF dan kedua target. |
| Mutasi | Tepi hilang, ekstra 100 ns, dan pergeseran waktu 2,1 µs. | Ketiganya terdeteksi dan kontrol bersih lolos. |

Pada model latihan, memperkecil Rdis mempercepat pengosongan dan dapat memperbesar ripple. Pada model Rev07, perubahan ambang, bias dan pembatas dilakukan bersamaan. Pengujian gabungan belum mengisolasi kontribusi tiap komponen.
