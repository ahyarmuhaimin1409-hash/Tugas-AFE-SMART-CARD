#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export OPENBLAS_NUM_THREADS=1 PYTHONDONTWRITEBYTECODE=1
mkdir -p hasil/raw
python3 sim/uji.py > hasil/sweep.log
python3 sim/cek_skematik.py
python3 run_analog.py > hasil/analog.log
python3 latihan.py > hasil/latihan.log
python3 batas.py
python3 test_fdt.py > hasil/fdt.log
iverilog -g2012 -s tb_r1_rx -o hasil/u.vvp integrasi/FPGA/02_rtl/r1_rx/rx_decoder.sv integrasi/FPGA/04_verification/tb/tb_r1_rx.sv
vvp hasil/u.vvp > hasil/unit_R1.log
python3 run_rx.py > hasil/rx.log
bash integrasi/build.sh > hasil/build.log 2>&1
python3 run_soc.py > hasil/transfer.log
python3 cek.py
