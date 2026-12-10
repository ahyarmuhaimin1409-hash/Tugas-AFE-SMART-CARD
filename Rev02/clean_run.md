# A4-D3 · Reproduksi dan audit

Dari root paket, jalankan berurutan: python antarmuka/cek.py, python Rev02/run_revision.py, python Rev02/regression.py, python Rev02/frame_trace.py. Dibutuhkan Python 3, NumPy dan libngspice; pengujian ini memakai ngspice 44.2. Loader replay kini membaca folder Sumber_AFE/results. Netlist dan log setiap simulasi tersimpan di hasil/decks dan hasil/logs, beserta status proses engine. Untuk memeriksa arsip ekstraksi jalankan sha256sum -c SHA256_Rev02.txt dari root. Simpan keluaran clean-run reviewer secara terpisah; log dapat memuat path lokal.

Bukti: hasil/replay.log; hasil/rf_fault_log.csv; SHA256_Rev02.txt pada root

Tindak lanjut: F4 menjalankan ulang secara independen, mencatat versi dan verdict.

Lanjutkan dengan `python Rev02/check_symbols.py` untuk oracle 10 waveform berbasis slot manual dan `python Rev02/check_release.py` untuk regresi CSV. Log run terintegrasi terdapat di hasil/clean_run.log.
