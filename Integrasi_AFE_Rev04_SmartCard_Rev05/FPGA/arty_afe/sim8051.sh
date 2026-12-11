#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
here=$(pwd)
python3 04_verification/python/gen_fw_rom_lanes.py
verilator --binary -j 3 --timing -Wno-fatal -Wno-ZERODLY --top-module tb_afe_8051 --Mdir obj_8051 \
  -I02_rtl/oc8051/rtl/verilog -y 02_rtl/oc8051/rtl/verilog \
  -f arty_afe/sources.f 02_rtl/r4_fdt_soc/{oc8051_fw_rom,soc_picc_8051_top}.sv arty_afe/tb_afe_8051.sv
cd 05_fpga/mem
"$here/obj_8051/Vtb_afe_8051" "+EDGES=$here/../AFE/Rev04/uji_rtl/kerja/three.edges"
