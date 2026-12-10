"""Bandingkan hasil simulator dengan arsip pada direktori results."""
import csv
import hashlib
from pathlib import Path
import subprocess
import sys
import tempfile

import numpy as np

root = Path(__file__).resolve().parents[1]
destination = Path(sys.argv[1]).resolve()
destination.mkdir(parents=True, exist_ok=False)
def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

with (destination / "perbandingan.csv").open("w", newline="") as stream:
    writer = csv.writer(stream)
    writer.writerow(["Kasus", "Data acuan", "Baris", "Kolom", "SHA256 netlist", "SHA256 acuan", "SHA256 ulang", "Nilai numerik sama"])
    outcomes = []
    for deck in sorted((root / "source").glob("*.cir")):
        with tempfile.TemporaryDirectory() as temp:
            with (destination / (deck.stem + ".log")).open("w") as log:
                subprocess.run([sys.executable, str(root / "source" / "engine.py"), str(deck)],
                               cwd=temp, stdout=log, stderr=subprocess.STDOUT, check=True)
            actual, = Path(temp).glob("*.dat")
            reference = root / "results" / actual.name
            values = np.loadtxt(actual, ndmin=2)
            equal = np.array_equal(values, np.loadtxt(reference, ndmin=2))
            outcomes.append(equal)
            writer.writerow([deck.stem, reference.relative_to(root), *values.shape, digest(deck),
                             digest(reference), digest(actual), "YA" if equal else "TIDAK"])
print(f"{sum(outcomes)} dari {len(outcomes)} keluaran identik secara numerik")
sys.exit(0 if len(outcomes) == 35 and all(outcomes) else 1)
