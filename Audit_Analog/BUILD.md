# Menjalankan model analog
Ekstrak seluruh ZIP. Dibutuhkan ngspice CLI untuk menjalankan deck individu atau Python 3 + NumPy + pustaka bersama libngspice untuk menjalankan pengujian otomatis. Rilis ini menggunakan ngspice 44.2 pada Linux. Jika NumPy 2.4+ menghapus np.trapz, gunakan NumPy 2.2.x untuk mereproduksi. Matplotlib diperlukan untuk membuat ulang gambar.

Dari root paket:
```sh
python source/run.py
python source/extra.py
(cd results && python ../source/engine.py ../source/XR01.cir > XR01.log)
(cd results && python ../source/engine.py ../source/XT01.cir > XT01.log)
python source/audit.py
python source/figures.py
```

Untuk mengulang satu analisis dengan executable standar:
```sh
cd results
ngspice -b ../source/RX01.cir
```

Xschem: masuk ke direktori xschem dan buka tag_rx.sch atau tag_tx.sch dari sana; pertahankan semua .sym di direktori tersebut. Jika simbol lokal tidak ditemukan, tambahkan direktori xschem hasil ekstraksi ke XSCHEM_LIBRARY_PATH melalui pengaturan. Simbol devices berasal dari library standar. Pilih netlist SPICE lalu simulasi; .control pada lembar menghasilkan RX_xschem.dat atau TX_xschem.dat dalam direktori kerja simulator. Nama node rf, env, rx, gate dan load mewakili titik uji. Nilai kutub model RF dan kontrol dapat diedit di blok MODELS. GUI Xschem belum diuji di lingkungan pembuat; deck modular ekuivalen telah dijalankan.

Semua .dat adalah kolom ASCII tanpa header; urutan setelah waktu/frekuensi sama dengan urutan vektor pada wrdata di .cir. Arus dalam ampere, tegangan dalam volt, waktu dalam detik, frekuensi dalam Hz. RX01.vcd dan TX01.vcd adalah jejak model untuk dibandingkan dengan ILA.
