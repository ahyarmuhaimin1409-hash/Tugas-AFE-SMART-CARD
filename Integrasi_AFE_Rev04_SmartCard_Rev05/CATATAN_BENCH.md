# Sebelum menyambungkan AFE ke Arty A7-100T

Status perangkat fisik masih TERBUKA. Paket ini tidak memuat pengukuran, sertifikat ISO, atau tanda tangan mentor. Semua bukti elektronik yang sudah tersedia berasal dari simulator.

| Titik | Periksa pada prototipe dengan FPGA dilepas | Bukti untuk dicatat |
|---|---|---|
| Antena dan penala | Ukur induktansi aktual serta resonansi setelah detektor, sakelar dan probe terpasang. Model memakai 1,5 µH. Kapasitansi total ideal sekitar 91,8 pF pada 13,56 MHz. Kurangi kapasitansi parasitik saat memilih kapasitor. | L, C, frekuensi resonansi, jarak dan sudut reader |
| Masukan komparator | Ukur maksimum dan minimum envelope untuk medan terkuat. Klip 9 V di simulasi bukan proteksi listrik. Periksa rentang common-mode dan batas absolut komponen pada catu aktual, termasuk saat catu mati. Jika memakai pembagi, hitung ulang kedua ambang serta beban detektor. | Part number, tegangan, ambang naik dan turun, toleransi dan delay |
| Keluaran RX_DATA | Idle tinggi, jeda aktif rendah. Uji lebar jeda minimal 1,6 µs sebagai target desain Rev04. Periksa chatter, overshoot, undershoot, arus injeksi dan kondisi salah satu board mati. Untuk open-drain, tentukan pull-up ke 3,3 V dan ukur waktu naik. | Osilogram di titik yang akan masuk JA4, spesifikasi VIH/VIL dan batas Artix-7 |
| Driver modulasi | Periksa ayunan RF dua polaritas. Tentukan topologi sakelar dan pengaruh dioda badan, RON pada drive aktual, batas VDS/VGS, daya resistor 330 Ω, serta perilaku OFF selama konfigurasi FPGA. Kandidat MOSFET belum disetujui. | Part number, skema, puncak tegangan/arus, kondisi tanpa catu |
| Generator | Dengan GPIO dilepas, set LOW 0 V dan HIGH 3,3 V untuk kandidat driver yang mendukungnya. Set beban instrumen sesuai terminasi aktual dan ukur langsung di pin. Uji 847,5 kHz kontinu hanya menguji sakelar. | Vmin, Vmax, frekuensi, offset dan impedansi beban |
| Uji gabungan | Cocokkan revisi board dengan XDC. JA4 input RX_DATA, JA3 modulasi, JA2 izin TX, JA1 IRQ debug. Verifikasi ground bersama dan urutan catu. Jangan hubungkan node RF ke Pmod. Periksa jalur sebelum menyalakan board. | Nomor board, diagram kabel, timing/DRC, ID bitstream dan persetujuan tim |
| Reader fisik | Picu dari akhir jeda RF terakhir reader dan ukur tepi pertama modulasi kartu. Uji REQA, anticollision dan SELECT pada beberapa kopling. Ukuran dalam fdt_model.csv memakai definisi marker model dan tidak menggantikan prosedur uji RF. | Trace dua kanal, FDT, balasan reader dan ketidakpastian |

Rujukan teknis: skema Digilent Arty A7 https://digilent.com/reference/_media/programmable-logic/arty-a7/arty-a7-e2-sch.pdf ; AMD DS181 https://docs.amd.com/v/u/en-US/ds181_Artix_7_Data_Sheet ; ISO/IEC 14443-3 klausul 6.2.1.1 ; instruksi terminasi generator Tektronix https://download.tek.com/manual/071292600web.pdf . Ikuti lembar data komponen dan revisi board yang benar-benar dipakai.
