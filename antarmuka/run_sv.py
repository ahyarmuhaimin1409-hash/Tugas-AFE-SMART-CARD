"""Jalankan dengan Icarus Verilog dan vvp di PATH."""
from pathlib import Path
import csv
import subprocess
root = Path(__file__).resolve().parent
def run(args):
    subprocess.run(args, cwd=root, check=True)
run(["iverilog","-g2012","-s","tb","-o","tb.vvp","afe_reference.sv","tb.sv"])
with (root/"replay.csv").open() as f:
    for r in csv.DictReader(f):
        case = r["Kasus"]
        rx = case.startswith("RX")
        run(["vvp","tb.vvp",f"+FILE={case}.mem",f"+N={r['Siklus']}",f"+RX={int(rx)}",
             f"+EDGES={r['Tepi_RX'] if rx else 0}",f"+BAD={0 if rx else r['Siklus_gate_menyimpang']}",
             f"+BITS={r['Bit']}",f"+DUMP={case}_rtl.vcd"])
