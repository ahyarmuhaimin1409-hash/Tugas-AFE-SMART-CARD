# Pemeriksaan ulang AFE dan decoder R1

Audit berbantuan AI pada 12 Desember 2026. Ini bukti simulasi tambahan. Penilaian independen F4 dan prediksi mandiri peserta tetap perlu dilakukan. Tidak ada bitstream atau salinan repositori dalam paket.

## Cara membaca hasil

- hasil/ab.csv memuat pasangan input yang sama untuk dua implementasi. Kolom tim pada rtl menunjuk ke decoder FPGA 890e50b, integrasi menunjuk ke decoder dalam paket Rev05 pada AFE 24e235e. Kolom phase memakai ns. passed=1 mensyaratkan byte benar, satu EOF dengan panjang dan flag short sesuai serta nol galat paritas. Kolom width (µs) pada Rev04 memakai ambang 1,65 V, sedangkan Rev06 memakai 0,8 V di PAD4. Jangan membandingkan angka lebar seolah ambang keduanya sama.
- Rev04 memakai 15 jejak dari uji.sh, tiap jejak dicoba pada fase 0 dan 37 ns. Rev06 memakai tiga jejak nominal ASK 2,0 µs. Tepi yang dikirim ke RTL memakai 1,65 V. SEL berarti anticollision 93 20 dan SELECT9 berarti SELECT penuh. Pengecekan CRC RX tidak diaktifkan di testbench R1 ini.
- hasil/ab.log juga menyimpan kontrol gabung_lemah untuk REQA. Sinyal setelah startup sudah rendah dan menghasilkan nol dari 14 tepi yang diharapkan. Berkas gabung_lemahREQA.edges sengaja kosong. Kondisi ini gagal di analog dan tidak dimasukkan ke enam uji nominal R1.
- hasil/soc6.log mencatat replay tiga frame nominal Rev06 pada simulasi 8051 dengan testbench Rev05. Sinyal TX dari SoC tidak diumpankan kembali ke model Rev06. Model Rev06 di sini memakai stimulus frame Rev05 dan TX analog dinonaktifkan. Pengujian tiga jeda asli Rev06 tersimpan dalam sweep.csv dan pulsa.csv. Rev05.log berisi keluaran uji.sh dengan jalur direktori kerja disingkat. Peringatan lebar bit Verilator perlu ditinjau tim RTL.
- Hasil Rev02 memakai 1001 sebagai acuan sweep. Ini tidak memenuhi bukti pola baru AEIDC-03. Pengujian ini memakai generator dan pembanding dari proyek. Jangan menganggapnya sebagai oracle independen atau hasil RF fisik.

## Mengulang pada Linux

Jalankan di direktori baru setelah ekstraksi. Dibutuhkan akses GitHub dan dependensi proyek. Lingkungan audit memakai Python 3.12.16, NumPy 2.3.5, libngspice 44.2, Icarus Verilog 12.0, vvp, Verilator 5.032, make dan g++ dengan dukungan coroutine. Pastikan perintah tersebut tersedia di PATH. Periksa kode sebelum menjalankannya. Hasil asli tetap berada di hasil/. Gunakan salinan kerja baru karena skrip proyek menulis ulang keluaran.

```bash
set -eu
git clone https://github.com/ahyarmuhaimin1409-hash/Tugas-AFE-SMART-CARD.git afe
git -C afe checkout --detach 24e235ef28a21adfec1c05f36f7249319f0530fa
git clone https://github.com/ahyarmuhaimin1409-hash/FPGA.git fpga
git -C fpga checkout --detach 890e50bc0a9aa114ab46b3106e19245544ea3fb6
cp -R afe/Integrasi_AFE_Rev04_SmartCard_Rev05 test5
cp -R afe/Rev06 test6
bash test5/uji.sh > run5.log 2>&1
python3 compare.py > ab.log
python3 soc6.py
python3 ringkas.py
```

Untuk memeriksa tabel yang disertakan tanpa tool HDL, cukup jalankan `python3 ringkas.py hasil/ab.csv`. Untuk mengulang Rev06 asli dan Rev02 setelah kloning, gunakan perintah berikut.

```bash
(cd test6 && python3 sim/uji.py && python3 sim/cek_skematik.py)
mkdir check2
cp -R afe/antarmuka afe/Sumber_AFE afe/Rev02 check2/
(cd check2 && python3 antarmuka/cek.py && python3 Rev02/run_revision.py && python3 Rev02/regression.py && python3 Rev02/frame_trace.py && python3 Rev02/check_symbols.py && python3 Rev02/check_release.py)
```

Untuk mengecek integritas paket audit sebelum mengulang, gunakan `sha256sum -c SHA256.txt` dari direktori berkas ini. Manifest berlaku untuk byte yang diekstrak tanpa konversi akhir baris. Model papan, lintasan fisik, identitas perangkat serta persetujuan G0 di luar cakupan paket.
