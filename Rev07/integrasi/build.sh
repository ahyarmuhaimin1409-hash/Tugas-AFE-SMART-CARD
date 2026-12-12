#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/FPGA"
python3 04_verification/python/gen_fw_rom_lanes.py
for adv in 0 5; do
verilator --binary -GADV="$adv" -j 3 --timing -Wno-fatal -Wno-ZERODLY --top-module tb_afe_8051 --Mdir obj_8051_$adv \
  -I02_rtl/oc8051/rtl/verilog -y 02_rtl/oc8051/rtl/verilog \
  -f arty_afe/sources.f 02_rtl/r4_fdt_soc/{oc8051_fw_rom,soc_picc_8051_top}.sv arty_afe/tb_afe_8051.sv
done
