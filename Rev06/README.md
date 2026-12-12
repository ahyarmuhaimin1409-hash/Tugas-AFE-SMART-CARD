# Rev06 • AFE Smart Card 13,56 MHz untuk Arty A7-100T

Mulai dengan **Skematik_Rev06.pdf**. Halaman 1–3 menunjukkan rangkaian, halaman 4 grafik simulasi, halaman 5 sambungan dan urutan uji. Paket ini adalah usulan prototipe diskret untuk mendampingi proyek Integrasi_AFE_Rev04_SmartCard_Rev05. Rev05 dan RTL tim tetap utuh. Gunakan catu eksternal terhadap medan RF dan clock lokal FPGA. Desain ini belum menjalani uji perangkat fisik.

## Berkas utama

| Tujuan | Berkas |
|---|---|
| Menelaah dan mengedit rangkaian | xschem/AFE_Rev06.sch, simbol lokal dan rev06.inc |
| Menjalankan simulasi acuan | sim/afe06.cir |
| Mengulang 24 kondisi dan uji fase | sim/uji.py |
| Memeriksa sambungan dan membuat VCD | sim/cek_skematik.py |
| Membaca hasil | hasil/sweep.csv, pulsa.csv, fase.csv, beda_arus.txt, antarmuka.vcd |
| Membandingkan versi percobaan lama | pembanding/iterasi_awal.csv dan berkas di folder itu |
| Memilih komponen, menelusuri pin dan merekam pengukuran | hardware/BOM.csv, koneksi.csv, uji_fisik.csv |
| Memeriksa arah port pada proyek Vivado yang sudah ada | fpga/cek_ja.tcl, fpga/referensi_ja.xdc |
| Memeriksa sumber komponen dan papan | REFERENSI.md |

## Menjalankan kembali

Ekstrak ZIP dahulu. Dari folder Rev06 gunakan Python 3.10 atau lebih baru, NumPy dan ngspice dengan perintah di bawah. Pengujian di sini memakai libngspice 44.2 dan NumPy 2.3.5 pada Linux. Skrip memilih program ngspice bila tersedia, lalu memakai libngspice melalui ctypes bila program tidak ada. Setiap uji berjalan di folder sementara. Siapkan sekitar 150 MB ruang kosong. Hasil di folder hasil akan diperbarui. Salin folder dahulu jika ingin mempertahankan pengujian sebelumnya.

```bash
python3 sim/uji.py
python3 sim/cek_skematik.py
```

Untuk satu simulasi nominal, jalankan perintah berikut di terminal dengan ngspice terpasang.

```bash
cd sim
ngspice -b afe06.cir
```

wave.dat memakai waktu dalam detik diikuti tegangan mask, rf, env, vp, ref, ja4, ja2, ja3, gate, drain, load, arus Lreader (A), tegangan y dan pad4. Seluruh tegangan dalam volt. Gunakan hasil/nominal.csv untuk sampel seragam setiap 2 ns. Buka hasil/antarmuka.vcd dengan GTKWave untuk melihat transisi digital pada kondisi nominal. VCD ini diperoleh dari tegangan analog dan stimulus simulasi. Belum ada eksekusi RTL atau firmware pada Rev06.

## Membuka Xschem

Dari folder Rev06 jalankan `cd xschem` lalu `xschem AFE_Rev06.sch`. Pertahankan semua file .sym dan rev06.inc dalam folder yang sama. Gunakan perpustakaan devices bawaan Xschem. Jika simbol lokal tidak ditemukan, masukkan direktori xschem paket ini dalam XSCHEM_LIBRARY_PATH. Teks net yang sama menghubungkan terminal walau tanpa kabel panjang. Gunakan PDF untuk menelusuri garis fisik. Nilai pada simbol Xschem adalah nominal. Nomor urut pin simbol mengikuti urutan model SPICE. Untuk pemasangan IC, ikuti nomor fisik pada koneksi.csv dan datasheet.

Kode TESTBENCH memakai `.include rev06.inc`. Bila mengekspor dari GUI, jalankan ngspice dari folder xschem atau salin rev06.inc di samping netlist dan gunakan folder tersebut sebagai direktori kerja. Pastikan nama node berlabel dan L1 tetap sesuai. Perubahan skematik dan file sim/afe06.cir bersifat terpisah.

Skrip periksa.py membaca koordinat label dan pin pada 29 instans dalam lembar ini dan menghasilkan cek_pin.cir. Skrip cek_skematik.py menjalankan hasil tersebut dan membandingkannya dengan nominal.csv. Pengujian menghasilkan selisih waktu tepi kurang dari 0,2 ns pada GATE dan PAD4. Ini pemeriksaan konektivitas terbatas pada tata letak berlabel yang disertakan. Ekspor GUI Xschem, DRC, PCB dan parasit tata letak belum diperiksa.

## Keputusan desain

1. L1 sebesar 1,5 µH membutuhkan sekitar 91,84 pF total pada 13,56 MHz. Nilai C1a dan C1b sebesar 82 pF dan 5,6 pF memberi ruang untuk kapasitansi dioda, jalur dan probe. Nilai akhir bergantung pada pengukuran. Rcoil 5 Ω, Rloss 10 kΩ, Cstray 1 pF dan rangkaian pembaca adalah bagian model. Jangan menambahkan Rcoil dan Rloss sebagai komponen terpisah pada loop. Simulasi memakai koefisien kopling 0,12 dan sumber 1 V puncak. Angka ini tidak menentukan jarak maupun batas kuat medan reader.
2. D1, R1 dan C2 mempertahankan detektor 4,7 kΩ dan 33 pF. R2/R3 membagi tegangan, R4 memberi umpan balik positif dan D3 membatasi ayunan di VP. Nilai 155 ns hanya hasil kali R1 dan C2. Pembagi, umpan balik dan kapasitansi ikut mempengaruhi respons aktual. D3 dapat mengalirkan arus ke VDD. Sumber ideal simulasi dapat menyerapnya, suplai fisik belum tentu. Jangan beri medan RF ketika modul mati. Rangkaian ini belum terbukti terlindungi pada semua medan atau pada peristiwa ESD.
3. U1 TLV3501 DBV aktif ketika pin 6 dihubungkan ke ground. REF = 3,3 × R6/(R5+R6) ≈ 0,30669 V. Dengan histeresis tipikal ±3 mV, ambang statis ENV ≈ (REF ± 0,003) × (1 + R2/R3 + R2/R4) − Vout × R2/R4. Saat naik gunakan tanda plus dan Vout rendah. Saat turun gunakan tanda minus dan Vout tinggi. Ambang ideal sekitar 1,006 V dan 0,587 V. Offset, tegangan keluaran, kebocoran dan riak dapat menggesernya. U1 diganti dalam iterasi karena model awal dengan tunda 40 ns menunjukkan pulsa ekstra pada medan 0,55 dan C1 +20%. Perubahan juga meliputi histeresis internal, kapasitansi dan model Pmod. Hasil tidak mengisolasi kinerja komponen sebenarnya.
4. U2 menggabungkan TX_EN dan TX_MOD aktif tinggi. Q1 menggunakan gerbang berpulldown dan D2 seri agar beban 330 Ω terutama bekerja pada setengah siklus positif. Arus parasit masih dapat mengalir saat gate rendah. Ukur amplitudo dan kontribusi harmonik terhadap pembaca. Nilai 330 Ω ialah titik awal. VGS 2,5 V dan arus 50 mA termasuk kondisi spesifikasi RDS(on) DMN26D0UT. Model MOS level 1, dioda, kapasitansi dan model waktu U1/U2 hanya pendekatan. Tidak ada macromodel resmi, model ESD, batas suhu, simulasi hidup-mati catu atau jaminan ketahanan.
5. Sinyal dibatasi ke domain 3,3 V dengan keluaran push-pull. Belum dipasang penerjemah level terpisah. Clock tetap berasal dari desain digital Rev05. Clock lokal 13,5625 MHz berbeda sekitar 184 ppm dari 13,56 MHz. Pembagian 16 menghasilkan 847,65625 kHz. Periksa pergeseran fase dan waktu balasan nyata sebelum menyimpulkan perlu pemulihan clock. Pemanenan energi RF, LDO dan POR kartu pasif berada di luar prototipe ini.

## Menafsirkan pengujian

- Sumber ASK memberi tiga jeda nominal 2 µs pada 6, 15 dan 24 µs. Setelah itu TX_MOD mempunyai frekuensi 847,5 kHz. Izin aktif pada 32–37 µs dan 39–44 µs. Pola ini sengaja menguji pemutusan izin di tengah pulsa, bukan bingkai protokol lengkap.
- Kolom min50_us memakai ambang VDD/2 pada PAD4 sesudah resistansi papan. min08_us memakai 0,8 V. Nol pada lebar menandai tidak adanya tiga pasangan tepi yang valid. Kriteria internal meliputi tepat tiga pulsa, min08_us ≥ 1,6 µs dan level tinggi ≥ 2 V pada waktu stabil. Fase.csv menghitung sampel pada 128 posisi fase clock lokal untuk data nominal. Sampling tersebut tidak memodelkan metastabilitas atau membuktikan keberhasilan dekoder.
- Logika gate diverifikasi pada waktu stabil di luar 2 ns sebelum sampai 35 ns sesudah transisi logika ideal. Untuk pengujian, target gate tinggi ≥ 2,5 V, rendah < 0,4 V, 10 pulsa dan arus positif R12 saat ON > 0,1 mA. Skenario tanpa_TX menuntut nol pulsa. Pengukuran ini menguji adanya modulasi, bukan sensitivitas reader. Beda arus primer dihitung terhadap kondisi tanpa_TX pada 32–44,5 µs dengan grid 2 ns.
- Pemeriksaan internal tambahan memakai −0,1 V < VP < VDD − 0,2 V, puncak positif VDS < 15 V dan |RF| < 10 V. Ini batas seleksi simulasi, bukan batas aman absolut. Pembatas D3 tidak menggantikan pengukuran masukan, injeksi arus dan kondisi suplai.
- 20 dari 24 skenario memenuhi kriteria. Pada gabung_lemah dan ekstrem_lemah VP tidak mencapai ambang. Pada ekstrem_kuat perpendekan jeda dan tegangan berlebih memicu peringatan. Kasus galat_C2 mengganti 33 pF menjadi 1 nF sebagai kontrol negatif. Jangan terapkan kasus ekstrem ini ke perangkat. Tidak ada dasar untuk menyamakan 20/24 dengan 30/30 uji RTL Rev05.
- Jika ingin mengulang iterasi pertama jalankan `python3 pembanding/uji.py`. Matriks lama terdiri dari 20 kondisi dan model lebih sederhana. Bandingkan hanya kasus yang sepadan. Versi final berada di sim/.

## Urutan sebelum menghubungkan FPGA

1. Gunakan PCB kecil atau adaptor RF dengan bidang ground dan jalur pendek. Hindari breadboard panjang. Tempatkan C5/C6 di pin catu masing-masing IC. Saat listrik mati cek polaritas, footprint, hubungan singkat dan arah konektor. Isi hardware/uji_fisik.csv.
2. Uji dengan FPGA dilepas. Gunakan satu sumber 3,3 V berarus terbatas. Verifikasi REF setelah stabil, lalu naikkan medan dari rendah. Ukur RF, ENV dan VP dengan probe kapasitansi rendah. Sesuaikan C1 pada konfigurasi terpasang. Hentikan pengujian bila ada arus balik, pemanasan atau batas operasi terlampaui. Matikan RF sebelum memutus suplai.
3. Periksa RX di J1.4. Untuk LVCMOS33 gunakan VIL ≤ 0,8 V dan VIH ≥ 2,0 V. Targetkan ayunan tetap dalam 0–3,3 V dan bandingkan lonjakan terhadap DS181. Ukur jeda dan cek tidak ada tepi tambahan. Uji TX terlebih dulu dengan generator 0–3,3 V yang level aktualnya diukur dan FPGA dilepas. Periksa VGS, VDS dua polaritas, daya R12 serta sinyal pembaca saat TX_EN rendah dan tinggi.
4. Bandingkan konektor JA dengan Master XDC dan nama port top yang digunakan. fpga/cek_ja.tcl hanya membaca penetapan pin pada desain yang telah dibuka di Vivado. Gunakan `source /lokasi/Rev06/fpga/cek_ja.tcl`. Nama dan polaritas tetap harus diperiksa. Template XDC dikomentari agar tidak menimpa proyek. Tidak ada bitstream baru. Uji skrip Tcl terbatas pada data tiruan.
5. Setelah pengukuran terpisah, matikan daya sebelum mengganti sambungan. Verifikasi satu catu dan ground bersama. Pastikan jalur TX tidak aktif selama konfigurasi. Gunakan pemutus atau isolasi TX bila keadaan saat boot belum terjamin. Periksa timing, CDC dan DRC. Uji kembali REQA, anticollision dan SELECT pada simulasi RTL dan alat nyata, termasuk waktu awal modulasi terhadap akhir ASK pembaca. Catat respons, jarak dan orientasi. Jangan memindahkan kompensasi waktu model Rev05 ke papan tanpa pengukuran.
