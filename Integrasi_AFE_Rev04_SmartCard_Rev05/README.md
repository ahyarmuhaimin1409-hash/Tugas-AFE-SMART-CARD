# Paket revisi 05 • Integrasi AFE Rev04 dan Smart Card

## Mulai di sini
Ekstrak ZIP. Dari direktori README ini jalankan `bash uji.sh` di Linux. Prasyarat adalah Python 3, NumPy, libngspice.so.0, Icarus Verilog beserta vvp, Verilator 5, make dan kompiler C++ yang mendukung coroutine. Validasi dilakukan dengan libngspice 44.2, Icarus 12 dan Verilator 5.032. Sediakan sekitar 1 GB ruang sementara. Hasil siap dibaca ada di folder bukti, laporan Word dan rekap Excel. Ini paket mandiri dari berkas terkait, bukan salinan lengkap kedua repositori.

## Perubahan dan bukti
- R1 mempertahankan perbaikan EOF dari paket sebelumnya. REQA 26 adalah frame tujuh bit. SEL di CSV berarti anticollision 93 20. SELECT9 adalah SELECT penuh 93 70 04 A2 B3 C4 D1 2F 60. Uji ketiga frame pada lima kondisi Rev04 dan dua fase menghasilkan 30/30. Rev03 disimpan sebagai pembanding.
- Nilai detektor di XT01.cir serta xschem/tag_tx.sch kini 4,7 kΩ dan 33 pF. Uji mengecek subcircuit dalam teks skematik, mensimulasikan netlist modular dan datar, lalu membandingkan gate, tegangan RF dan beban. GUI Xschem belum dipakai untuk mengekspor ulang.
- Uji nominal tiga frame memutar ulang tepi komparator ngspice dengan jeda antarkomando pada host FSM serta SoC dengan inti OC8051 dan ROM fw_picc_full.mem. Firmware yang sama menghasilkan ATQA, UID+BCC dan SAK+CRC. Bukti ada di afe_8051.log. Pengujian ini meliputi satu urutan nominal, tidak memvalidasi semua perintah dan lintasan firmware.
- R4 menghitung dari kembalinya RX_DATA ke level tinggi setelah jeda. Untuk membandingkan waktu di model RF, cek_integrasi.py mempertahankan sumbu waktu stimulus pembaca dan menggunakan dua rangkaian koil, dengan serta tanpa sakelar beban aktif. Marker adalah saat selisih arus primer melampaui 10% puncak absolut dalam 0,4 µs pertama. Titik awal menggunakan waktu berakhirnya ASK pada sumber ideal. Pengukuran model FSM dilakukan untuk tiga frame nominal. Edisi simulasi kalibrasi memakai FDT_ADVANCE=5, dipilih dari hasil tanpa kompensasi. Ambang regresi 1,5 siklus adalah target internal. Parameter untuk board tetap 0. Nilai kalibrasi model belum diukur terhadap reader fisik dan bukan klaim kepatuhan ISO.
- ATQA juga berhasil didekode dari riak arus kumparan melalui cek_atqa_kumparan.py. Jalur analog dimodelkan bertahap; pengaruh balasan terhadap firmware setelah transmisi dalam rangkaian RF tertutup belum diuji.

## Target Vivado, belum dibangun
Dari folder FPGA, gunakan salah satu perintah berikut pada shell dengan Vivado:
- `vivado -mode batch -source arty_afe/build.tcl` membangun target demonstrasi host FSM.
- `vivado -mode batch -source arty_afe/build.tcl -tclargs 8051` memilih target dengan firmware asli. Empat file ROM lane sudah disertakan dan dapat dibuat ulang dengan gen_fw_rom_lanes.py.
- Hasil jika berhasil ada di arty_afe/build_arty_afe_top atau arty_afe/build_arty_afe_8051_top. Tinjau laporan timing kedua arah, CDC, DRC, clock, I/O, dan hasil hardware. Jangan menggunakan bitstream lama yang masih memutar ROM stimulus.
- Kedua top memakai clock lokal dari 100 MHz, bukan clock recovery dari reader. Pada target firmware, clock CPU 54,25 MHz dan koprosesor 13,5625 MHz. Periksa fase clock, reset, dan jalur lintas domain melalui Vivado serta pengukuran board.

## Asal sumber
AFE berbasis commit 6a5b322 dari ahyarmuhaimin1409-hash/Tugas-AFE-SMART-CARD. FPGA berbasis commit 890e50b dari ahyarmuhaimin1409-hash/FPGA. OpenCores berasal dari freecores/8051 pada commit f1a1ce31640c3e5c67935b649235e644462365a5 (cocok dengan gitlink). Pemberitahuan hak cipta ada dalam sumber. Untuk paket ini dipilih RAM perilaku bawaan, pragma full_case/parallel_case lama dilepas, dan sinyal tunggu SFR pada dekoder tidak diterapkan saat pembacaan RAM tidak langsung atau stack. Sebelum perbaikan terakhir firmware berulang saat boot. Uji setelah perbaikan mencakup bitstream firmware yang tersedia dalam proyek. Wrapper Arty dibuat untuk paket ini; bukan rekonstruksi terverifikasi dari proyek Vivado lama.

Baca CATATAN_BENCH.md sebelum merakit. Rekaman Rev03 dan repositori GitHub asli tidak diubah. Log uji fisik, BOM final dan persetujuan reviewer tetap terbuka.
