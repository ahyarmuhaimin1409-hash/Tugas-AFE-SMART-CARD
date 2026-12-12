# Rev07 • AFE Smart Card 13,56 MHz

Mulai dari **AFE_Rev07.pdf**. Halaman 2–3 menunjukkan rangkaian, dan halaman 4 membedakan hasil SoC dari latihan. Paket ini memuat revisi model, kode simulasi, patch, dokumentasi dan hasil. Simulasi belum mengesahkan papan atau kepatuhan ISO.

## Pemakaian

1. Ekstrak ZIP. Letakkan folder Rev07 di samping Rev06 jika ingin menambahkan revisi ini pada proyek AFE. Pertahankan versi lama. Folder integrasi/FPGA sudah memuat decoder yang dikoreksi beserta RTL, testbench dan ROM yang diperlukan.
2. Di direktori Rev07, jalankan `python3 cek.py` untuk memeriksa tabel yang tersimpan tanpa simulator. Baca hasil/ringkasan.txt bila hanya ingin meninjau hasil. Cek byte berkas sebelum pengulangan dengan `sha256sum -c SHA256.txt` pada Linux.
3. Untuk membangun ulang, gunakan salinan terpisah dan jalankan `bash uji.sh` di Linux. Proses ini menulis ulang keluaran. Prasyarat tercantum di version.txt. Berkas NPZ berisi data mentah dan juga dihasilkan kembali oleh skrip. Hasil rebuild dapat berbeda pada digit terakhir dan pada metadata. Bandingkan kriteria, bukan hash log baru dengan log lama.
4. Uji cepat analog dapat dijalankan dengan `python3 sim/uji.py` lalu `python3 sim/cek_skematik.py`. Untuk Xschem, buka xschem/AFE_Rev07.sch dari direktori xschem dan pertahankan simbol lokal serta rev07.inc. Skrip periksa.py khusus membaca koordinat label pada tata letak ini. Ekspor GUI Xschem, DRC dan layout belum diuji.
5. Baca requirements.md, ICD.md dan fault_records.md sebelum menafsirkan hasil. Tinjau reviewer_verdict.md bersama mentor. Tidak ada prediksi individual atau tanda tangan buatan.

## Patch khusus repositori FPGA

Patch **integrasi/FPGA_R1.patch** mengubah rx_decoder.sv dan tb_r1_rx.sv pada repositori FPGA commit 890e50b. Ini menyamakan cara menangani bit nol EOF dengan versi integrasi. Salinan paket ini sudah memakai perbaikan tersebut. Untuk repo FPGA yang terpisah, periksa `git status`, lalu dari root repo jalankan `git apply --check /lokasi/Rev07/integrasi/FPGA_R1.patch`. Jika sesuai dan R1 menerima revisi, gunakan `git apply /lokasi/Rev07/integrasi/FPGA_R1.patch`. Ganti /lokasi dengan lokasi sesungguhnya. Jangan menerapkan patch dua kali. Periksa kembali generator ROM tim yang menggunakan pola EOF lama. Patch ini tidak otomatis mengubah sumber internal ROM menjadi pin eksternal.

## Peta bukti

| Pertanyaan | Sumber atau hasil |
|---|---|
| Komponen apa yang berubah? | hardware/BOM.csv, hardware/koneksi.csv, AFE_Rev07.pdf, sim/afe07.cir |
| Apakah pulsa valid? | acuan/Rev06.csv, hasil/sweep.csv, pulsa.csv, fase.csv dan antarmuka.vcd |
| Bagaimana dampak L, k dan probe? | run_analog.py dan hasil/matching.csv |
| Apakah daya dihitung pada interval aktual? | hasil/daya.csv dan ramp.csv |
| Apakah versi R1 baru bekerja? | run_rx.py, hasil/integrasi.csv, unit_R1.log dan *.edges |
| Apa yang dilakukan firmware? | hasil/soc0.log, soc5.log, soc0.csv dan soc5.csv |
| Kapan gerbang dan beban merespons? | hasil/timing_soc0.csv dan timing_soc5.csv |
| Di mana hasil latihan? | hasil/expected.csv, observed.csv, comparison.csv, batas.csv, mutations.csv dan timing_budget.csv |
| Bagaimana menelusuri ulang? | hasil/raw/*.cir, *.log, *.txt dan data *.npz pada arsip mentah |

Untuk membaca NPZ gunakan `numpy.load(nama_file)["wave"]`. Baris pertama adalah waktu dalam detik. Urutan berikutnya sama dengan daftar sinyal pada baris wrdata di berkas .cir terkait. Sweep AC menyimpan deck dan log serta tabel titik puncak. Replay frame menyimpan deck, log dan tepi digital. Versi analog dari seluruh sampel frame panjang dapat dibuat lagi dari deck. Tidak ada klaim bahwa semua node diukur secara fisik.

## Asal desain

Acuan [AFE](https://github.com/ahyarmuhaimin1409-hash/Tugas-AFE-SMART-CARD/tree/24e235ef28a21adfec1c05f36f7249319f0530fa) memakai skematik Rev06 dan sumber integrasi Rev05. Acuan [FPGA](https://github.com/ahyarmuhaimin1409-hash/FPGA/tree/890e50bc0a9aa114ab46b3106e19245544ea3fb6) dipakai sebagai pembanding. Hak dan pemberitahuan OpenCores mengikuti sumber di integrasi/FPGA/02_rtl/oc8051. Referensi pabrikan berada di REFERENSI.md. Tantangan mengacu pada WBS Rev4, Workbook Rev5, evaluasi 05 dan remedial 06 Rev01. Perubahan berbantuan AI dijelaskan di AI_record.md.
