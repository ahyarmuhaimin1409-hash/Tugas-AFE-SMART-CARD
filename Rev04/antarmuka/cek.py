"""Replay AFE pada grid 100 MHz. Python 3 + NumPy. Jalankan dari folder ini."""
from pathlib import Path
import csv
import numpy as np

ROOT = Path(__file__).resolve().parent
SOURCE = ROOT.parent / "Sumber_AFE" / "results"
CLK_NS = 10
BIT = 944
CASES = ["RX01","RX03","RX11","RX22","TX01","TX02","TX03","TX04"]

def replay(case, analog):
    time = analog[:, 0]
    cycle = np.arange(int(np.floor(time[-1] * 1e9 / CLK_NS)) + 1)
    index = np.searchsorted(time, cycle * CLK_NS * 1e-9, side="right") - 1
    sampled = analog[np.maximum(index, 0)]
    rx = case.startswith("RX")
    pin = (sampled[:, 4] > 1.65) if rx else np.ones(len(cycle), bool)
    req, rst, gate = [np.zeros(len(cycle), bool) if rx else sampled[:, j] > .5 for j in (1, 2, 3)]
    # Dua FF, nilai yang terlihat logika sebelum update pada tepi ke-i.
    sync = np.r_[False, False, pin[:-2]]
    observed = sync[cycle >= 400]
    edges = np.count_nonzero(observed[1:] != observed[:-1])
    bits = []
    prev = 0
    if rx:
        for i in range(4):
            start = 400 + i * BIT
            first, middle = not sync[start+160], not sync[start+632]
            bit = "1" if middle and not first else "0" if not middle and first == (prev == 0) else "?"
            bits.append(bit)
            prev = int(bit) if bit != "?" else -1
    mismatch = np.count_nonzero(gate != (req & ~rst))
    verdict = (bits == list("1001") and edges == 6) if rx else mismatch == 0
    # Satu nibble per siklus, urutan MSB ke LSB: RX, REQ, RESET, GATE AFE.
    words = (pin.astype(int)<<3) | (req.astype(int)<<2) | (rst.astype(int)<<1) | gate.astype(int)
    (ROOT/(case+".mem")).write_text("".join(f"{value:x}\n" for value in words))
    return [case,len(cycle),"".join(bits) if rx else "-",int(edges) if rx else "-",int(mismatch) if not rx else "-", "LOLOS" if verdict else "GAGAL"]

def main():
    rows = [replay(case, np.loadtxt(SOURCE / f"{case}.dat")) for case in CASES]
    with (ROOT/"replay.csv").open("w",newline="") as f:
        w=csv.writer(f);w.writerow(["Kasus","Siklus","Bit","Tepi_RX","Siklus_gate_menyimpang","Status_spesimen"]);w.writerows(rows)
    for row in rows:
        expected = row[0] in ("RX01","RX03","RX22","TX01")  # Rev04: RX03 (fase 180) kini lolos
        assert (row[-1]=="LOLOS") == expected, row
        print(*row)

if __name__ == "__main__":
    main()
