# A1-D4 · Keputusan sambungan FPGA

G0 hardware BLOCKED. Board/revisi, pin/bank, VCCO, standar I/O, VIH/VIL, batas absolut, kemampuan arus, proteksi, impedansi dan ground probe belum diketahui. Ambang VIH/VIL menentukan pembacaan digital; batas absolut membatasi stres komponen. Nilai model 3,3 V tidak menetapkan salah satunya. Tidak ada sambungan RF langsung ke FPGA.

Bukti: Kontrak TP di afe_icd.md

Tindak lanjut: R4 dan mentor mencocokkan skema serta datasheet aktual, menyetujui proteksi dan kondisi power-up sebelum bench.
