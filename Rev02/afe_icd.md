# A1-D1 · Kontrak listrik dan titik ukur

Reader AC → kumparan primer ⇄ kumparan tag → RF → dioda → ENV → komparator → RX_DATA → dua FF. Pada TX, kendali digital → sakelar → perubahan impedansi tag → arus primer. Ground 0 adalah referensi lokal simulasi pada kedua rangkaian; kopling medan dimodelkan dengan Klink.

TP drive: 0,55 atau 1 Vpk, impedansi seri 25 Ω ditambah 1 Ω primer. TP RF: sinus bipolar, impedansi bergantung f, k, R dan C. TP ENV: tegangan searah dengan ripple, Rdis 10 kΩ ke ground. TP RX: tinggi saat carrier hadir, rendah saat jeda; rail ideal 3,3 V, Ron 1 Ω, Roff 1 GΩ, pulldown 100 kΩ. TP gate: kendali perilaku 0/1 dengan Vt 0,5 V. Supply nyata, toleransi rail, impedansi masukan, batas pin dan arus clamp OPEN.

Bukti: hasil/trace_combined.csv dan netlist RX22, TX01

Tindak lanjut: R4 memeriksa kontrak serta datasheet board sebelum tanda tangan.
