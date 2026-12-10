# Rev04 — Penyesuaian detektor RX terhadap R1 `rx_decoder.sv`

## Masalah di Rev03
- AFE menunda tepi turun ±1,06 µs tetapi tepi naik hanya ±0,13 µs. Jeda 2,3 µs di udara tersisa 0,93–1,76 µs di RX_DATA (RX01: 1,36 µs).
- R1 mengunci grid bit pada tepi turun SOF dan mengambil 3 sampel (majority) pada siklus 14/18/22. Dengan `tb_r1_rx.sv` asli, R1 baru lolos bila jeda di `afe_rx_in` ≥ 20 siklus Fc (≈ 1,47 µs). Pada 19 siklus atau kurang, REQA, frame standar, dan uji paritas semuanya GAGAL.
- Penyebab dasarnya: R1 diverifikasi dengan jeda digital 32–34 siklus (`tb_r1_rx.sv`, `rf_stimulus.mem`), sedangkan AFE Rev03 memperpendek jeda.

## Syarat antarmuka baru (tambahkan ke ICD)
Jeda rendah di RX_DATA ≥ 1,6 µs (≥ 22 siklus Fc) pada worst case, termasuk jeda masuk 2,0 µs. Batas R1 sendiri 20 siklus, sehingga tersisa margin ±2 siklus.

## Perubahan rangkaian
| Komponen | Rev03 | Rev04 | Alasan |
|---|---|---|---|
| Rdis | 10 kΩ | **4,7 kΩ** | τ turun dari 470 ns ke 155 ns, envelope lebih cepat turun saat jeda |
| Cenv | 47 pF | **33 pF** | sama |
| Komparator | Vt 0,4 V tanpa histeresis | **Schmitt, Vt 0,8 V ± 0,2 V** (naik 1,0 V, turun 0,6 V) | ambang lebih tinggi memotong envelope lebih awal; histeresis mencegah chatter akibat ringing carrier |

Coil, Ctune, Rloss, dan jalur TX tidak diubah. Model: `Sumber_AFE/source/run.py` (konstanta `RDIS_K`, `CENV_P`, `VTH`, `HYST`), `XR01.cir`, `xschem/tag_rx.sch`.

## Hasil
**Sweep RX (`Sumber_AFE/results/rx_sweep.csv`)**
- Semua kasus lolos dengan jeda keluar minimum 1,77–2,33 µs. Delay tepi turun nominal 388 ns (Rev03: 1063 ns).
- Jeda masuk 2,0 µs (RX25–29: nominal, drive 0,55, noise 0,10, Ct 1,2, Cenv 47 pF) memberi jeda keluar ≥ 1,77 µs.
- RX03/RX04 (fase 180°/270°), yang GAGAL di Rev03, kini LOLOS. RX19 (noise 0,65 Vpk) juga kini LOLOS.
- Spesimen fault tetap GAGAL: RX11 (Cenv 1 nF), RX12 (Vt 4 V), RX13 (inversi), RX14 (klip 0,25 V), RX15 (offset), RX24 (jitter). RX30 (Rev04 tanpa histeresis) GAGAL karena chatter, jadi histeresis memang wajib.

**AFE → RTL langsung (`uji_rtl/afe_ke_rtl.csv`)**
Keluaran ngspice untuk frame REQA (0x26) dan SEL (0x93 0x20) diputar ke `rx_decoder.sv` asli, dengan 2 fase clock.

| Kondisi | Rev03 | Rev04 (jeda keluar) |
|---|---|---|
| Nominal, jeda 2,3 µs | 2/4, tergantung fase clock (18,5 siklus) | 4/4 LOLOS (28,6 siklus) |
| Jeda 2,0 µs | 0/4 | 4/4 (24,6) |
| Jeda 2,0 µs + drive 0,55 | 4/4 | 4/4 (27,6) |
| Jeda 2,0 µs + noise 0,10 | 0/4 | 4/4 (24,4) |
| Jeda 2,0 µs + Ct 1,2 | 4/4 (19,9, nyaris batas) | 4/4 (27,3) |

**Antarmuka (`antarmuka/`)**
Vektor .mem dan `replay.csv` dibuat ulang dari data Rev04. `run_sv.py` menghasilkan 8/8 "Sesuai acuan". RX03 kini termasuk kasus yang lolos.

**TX dan FDT**
Logika gate tidak berubah: TX01 LOLOS, TX02–04 GAGAL sesuai harapan, dan FD01/02 tetap 1172/1236 siklus.

## Trade-off yang harus dicatat
- **Kekuatan load modulation turun.** Rdis 4,7 kΩ membebani node RF lebih berat: Iload puncak 11,2 → 9,7 mA, dan Delta arus reader puncak ±7,65 → ±6,48 mA (−15 %). Perlu dicek terhadap syarat amplitudo load modulation ISO/IEC 14443-2 pada uji bench.
- **Sensitivitas medan lemah.** Untuk syarat jeda keluar ≥ 1,6 µs, drive minimum adalah 0,35 (tuning nominal) dan 0,65 (Ct 1,2). Rev03 tidak pernah memenuhi syarat 1,6 µs.
- **Alternatif bila TX lebih penting:** Rdis 10 kΩ + Cenv 22 pF + Schmitt 0,8 ± 0,2 V. TX tidak turun (Iload 11,5 mA) dan semua 14 skenario dasar lolos (jeda minimum 1,67 µs), tetapi pada sudut Cenv +45 % dengan noise (1,55 µs) dan Vt −0,2 V (1,58 µs) jedanya di bawah 1,6 µs, meskipun masih di atas batas R1 1,47 µs.

## Reproduksi
```sh
cd Rev04/Sumber_AFE
python source/run.py && python source/extra.py
(cd results && python ../source/engine.py ../source/XR01.cir > XR01.log && python ../source/engine.py ../source/XT01.cir > XT01.log)
python source/audit.py && python source/figures.py
cd ../antarmuka && python cek.py && python run_sv.py
cd ../uji_rtl && python afe_ke_rtl.py <path>/Smart_Card_14443A/02_rtl/r1_rx/rx_decoder.sv
```
Dijalankan dengan ngspice-42 (libngspice), NumPy, dan Icarus Verilog 12.0. Rilis lama memakai ngspice 44.2, dan hasil Rev03 yang dijalankan ulang di sini identik (RX01: 1,364 µs / 1063,4 ns).

## Belum termasuk
- Laporan Word belum diperbarui. Bagian yang terdampak: deskripsi detektor/komparator, tabel RX sweep (kini RX01–30), gambar rangkaian, tabel TX (Iload), dan ICD (syarat jeda ≥ 1,6 µs).
- Data_Verifikasi_AFE_Final.xlsx dan rekaman Rev02/Rev03 dibiarkan apa adanya sebagai jejak bukti.
- Uji R2 TX RTL ke AFE, PCB, dan ILA belum dijalankan.
