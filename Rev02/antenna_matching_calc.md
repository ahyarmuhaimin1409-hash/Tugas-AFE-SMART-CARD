# A1-D2 · Resonansi dan bandwidth

Resonansi terisolasi f₀ = 1/(2π√LC). Untuk L = 1,5 µH dan C = 91,84 pF diperoleh 13,560 MHz. Kenaikan C sebesar 20% memberi 12,379 MHz. Dengan k = 0,12 dan Rtag = 5 Ω, Python dan SPICE sama-sama menemukan puncak loaded 13,525 dan 12,275 MHz.

Bandwidth dihitung antara dua crossing gain puncak/√2 dengan interpolasi linear; Q = fpeak/BW. Pada kondisi tersebut BW menyempit dari 1,454 ke 1,074 MHz dan Q berubah dari 9,301 ke 11,430. Laporan awal menggunakan titik grid sehingga Q sedikit berbeda. Beban primer yang direfleksikan ke tag berubah dengan frekuensi. Tambahan probe 10 pF menurunkan puncak nominal menjadi 12,775 MHz. Sweep mencakup 36 konfigurasi; semua nilai L, k, rugi dan C probe adalah asumsi.

Bukti: hasil/matching.csv; run_revision.py, fungsi ac

Tindak lanjut: A1/R4 mengganti asumsi dengan data komponen dan pengukuran.
