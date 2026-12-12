# ICD AFE–FPGA • kandidat Rev07 untuk R4

| Net | Arah dari FPGA | Batas atau arti |
|---|---|---|
| JA1 G13 irq | keluar | Debug saja. J1.1 tidak disambungkan ke AFE. |
| JA2 B11 afe_tx_en | keluar | Aktif tinggi, R8 10 kΩ ke GND. Rendah saat boot dan reset. |
| JA3 A11 afe_tx_out | keluar | Modulasi aktif tinggi. R9 10 kΩ ke GND. |
| JA4 D12 afe_rx_in | masuk | Push-pull U1 melalui R7 100 Ω. Tinggi ketika carrier nominal ada, rendah saat jeda. |
| JA5 GND | referensi | Ground bersama. |
| JA6 3V3 | catu | Satu sumber setelah peninjauan R4. Anggaran arus aktual OPEN. |

XDC aktif berasal dari integrasi/FPGA/arty_afe/arty_afe.xdc. Template fpga/referensi_ja.xdc dinonaktifkan. Gunakan top arty_afe_8051_top untuk sumber RX eksternal. Rilis FPGA skenario 1 dengan stimulus ROM tidak boleh diasumsikan memiliki arah JA4 yang sesuai. Setelah G0, tim R4 memeriksa tegangan bank, arah, DRC, CDC, timing, urutan boot dan isolasi TX. Perintah persiapan Vivado dari integrasi/FPGA adalah `vivado -mode batch -source arty_afe/build.tcl -tclargs 8051`. Belum dijalankan dalam pekerjaan ini. Jangan sambungkan RF, ENV, VP atau REF ke pin digital.

Model reader 25 Ω + 1 Ω dan k nominal 0,12. Nilai resistor jalur papan 200 Ω, pad, probe, tegangan operasi dan proteksi aktual perlu diverifikasi terhadap revisi fisik. D4 dan D5 memakai asumsi generik BV 5,1 V, Cjo 1 pF, Rs 2 Ω. Pada drive 4 Vpk, pasangan ini menyerap sekitar 18,87 mW rata-rata pada 0–46 µs dengan puncak 194,9 mW di model. Belum ada part number tervalidasi. Jangan menggunakan medan ekstrem sebagai instruksi bench.

Titik ukur simulasi meliputi RF, ENV, VP, REF, PAD4, izin R4, TX_EN, TX_MOD, GATE serta arus (Vload−Vdrain)/330. Urutan pengukuran fisik ditunda sampai G0. Isi hardware/uji_fisik.csv dengan lima percobaan, identitas papan, tanggal, instrumen, kalibrasi, bandwidth, kapasitansi probe, trigger dan ketidakpastian apabila bench sudah disetujui.
