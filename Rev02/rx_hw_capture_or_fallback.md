# A2-D4 · Asal dan penyelarasan trace RX

Trace berasal dari netlist transient, disampel dengan nilai terakhir sebelum/saat tepi grid. CLK referensi 100 MHz; grid 10 ns dan dua FF ideal. Trigger untuk kasus combined adalah awal jeda RF pertama. Pada trace simbol, nol tetap awal simulasi; pengamatan dibuka setelah idle pada 3,5 µs. Pulsa yang berada di antara dua sampling edge bisa hilang. Perilaku metastabil dan offset trigger alat belum terukur.

Bukti: hasil/rx_symbol_trace.csv dan hasil/trace_combined.csv

Tindak lanjut: R1 memerlukan RTL-SIM tim, kemudian capture ILA sesudah G0 hardware.
