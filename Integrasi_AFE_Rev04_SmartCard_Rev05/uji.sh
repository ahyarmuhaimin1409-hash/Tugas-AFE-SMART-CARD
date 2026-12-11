#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
d=$(pwd)
python3 AFE/Rev04/uji_rtl/afe_ke_rtl.py FPGA/02_rtl/r1_rx/rx_decoder.sv
cd FPGA
iverilog -g2012 -s tb_r1_rx -o tb_r1.vvp 02_rtl/r1_rx/rx_decoder.sv 04_verification/tb/tb_r1_rx.sv
vvp tb_r1.vvp
python3 04_verification/python/gen_rf_mem.py
verilator --binary --timing -Wno-fatal --top-module tb_demo -f arty_afe/sources.f arty_afe/tb_demo.sv
./obj_dir/Vtb_demo
./obj_dir/Vtb_demo "+EDGES=$d/AFE/Rev04/uji_rtl/kerja/Rev04_baru_nominal_REQA.edges" "+TRACE=$d/tx_trace.txt"
python3 "$d/AFE/Rev04/uji_rtl/cek_atqa_kumparan.py" "$d/tx_trace.txt"
python3 "$d/AFE/Rev04/uji_rtl/cek_integrasi.py"
verilator --binary --timing -j 3 -Wno-fatal --top-module tb_demo -GFDT_ADVANCE=5 --Mdir obj_cal -f arty_afe/sources.f arty_afe/tb_demo.sv
python3 "$d/AFE/Rev04/uji_rtl/cek_integrasi.py" --kalibrasi
bash arty_afe/sim8051.sh
