# A4-D2 · Uji mutasi dan batas numerik

Oracle memuat tabel slot untuk 1001 yang ditulis terpisah dari generator. Checker edge mengharuskan urutan arah dan waktu tiap tepi. Uji menghilangkan jeda, menambah pulsa, dan menggeser jeda; kontrol dan geser 1,79 µs lolos, geser 1,81 µs gagal pada batas +1,8 µs. Uji toleransi memakai grid 10 ns. Perbandingan analitis AC adalah pemeriksaan implementasi persamaan. Kesamaan data hasil ulang saja hanya menguji repeatability.

Bukti: rf_oracle.py; regression.py; hasil/mutations.csv

Tindak lanjut: F4 perlu menetapkan expected dari spesifikasi eksternal untuk mengurangi kesalahan bersama.
