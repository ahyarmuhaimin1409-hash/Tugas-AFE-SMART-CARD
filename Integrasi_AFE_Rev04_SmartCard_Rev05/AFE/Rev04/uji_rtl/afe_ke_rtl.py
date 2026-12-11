"""Rev04: frame ISO 14443-A lengkap -> model AFE (ngspice) -> rx_decoder.sv R1 asli (Icarus Verilog).

Pemakaian (dari folder mana pun):
    python afe_ke_rtl.py <path rx_decoder.sv>
Butuh: Python 3 + NumPy, libngspice, iverilog (-g2012) dan vvp di PATH.
Hasil: afe_ke_rtl.csv dan folder kerja/ (deck, .dat, file tepi, log).
"""
from pathlib import Path
import csv, subprocess, sys, tempfile
import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / 'Sumber_AFE' / 'source'))
import run as afe  # rfcore(), detector(), CT, BIT dari model Rev04

WORK = HERE / 'kerja'
WORK.mkdir(exist_ok=True)
T0 = 4e-6  # awal frame, setelah medan stabil

def sequences(bits, iso_eof):
    """Bit -> urutan Modified Miller (X/Y/Z). SOF = Z."""
    seq, prev = ['Z'], 0
    for b in bits:
        seq.append('X' if b else ('Y' if prev else 'Z'))
        prev = b
    if iso_eof:                       # ISO 14443-2: logika 0 lalu Y
        seq.append('Y' if prev else 'Z')
    seq.append('Y')                   # EOF seperti tb_r1_rx.sv
    return seq

def frame_bits(kind):
    if kind == 'REQA':
        return [(0x26 >> i) & 1 for i in range(7)], ['26'], True
    out = []
    payload = {"SEL": bytes.fromhex("93 20"), "SELECT9": bytes.fromhex("93 70 04 A2 B3 C4 D1 2F 60")}[kind]
    for byte in payload:
        d = [(byte >> i) & 1 for i in range(8)]
        out += d + [1 - (sum(d) & 1)]  # paritas ganjil
    return out, [f'{b:02x}' for b in payload], False

def pause_starts(seq):
    starts = []
    for i, s in enumerate(seq):
        if s == 'Z': starts.append(T0 + i * afe.BIT)
        if s == 'X': starts.append(T0 + (i + .5) * afe.BIT)
    return starts

def comparator(design, noise):
    sense = f"Bsense sense 0 V=min(v(env),9)+{noise}*sin(2*pi*2meg*time)"
    if design['hyst']:
        return sense + f"""
Vlogic rail 0 3.3
Srx rail rx sense 0 hcmp
.model hcmp SW(Ron=1 Roff=1e9 Vt={design['thr']} Vh={design['hyst']})
Rout rx 0 100k"""
    return sense + f"\nBrx rx 0 V=3.3*u(v(sense)-{design['thr']})"

def simulate(tag, design, starts, width, ampl, detune, noise, tstop):
    afe.RDIS_K = design['rdis']
    on = '+'.join(f'(u(time-{s:.12g})-u(time-{s + width * 1e-6:.12g}))' for s in starts)
    deck = WORK / f'{tag}.cir'
    deck.write_text(f"""* {tag}
Bdrive drive 0 V={ampl}*(1-({on}))*sin(2*pi*13.56meg*time)
{afe.rfcore(afe.CT * detune)}
{afe.detector(design['c'])}
{comparator(design, noise)}
.control
set wr_singlescale
set numdgt=10
tran 5n {tstop * 1e6:.3f}u 0 2n
wrdata {tag}.dat v(rx)
.endc
.end
""")
    (WORK / f'{tag}.dat').unlink(missing_ok=True)  # never reuse stale analog output
    subprocess.run([sys.executable, str(afe.SRC / 'engine.py'), str(deck)], cwd=WORK,
                   capture_output=True, text=True, check=True)
    t, y = np.loadtxt(WORK / f'{tag}.dat').T
    level = y > 1.65
    ix = np.flatnonzero(level[1:] != level[:-1]) + 1
    ix = ix[t[ix] > 3.5e-6]           # abaikan start-up medan
    lows = [(t[ix[k + 1]] - t[ix[k]]) * 1e6 for k in range(len(ix) - 1) if not level[ix[k]]]
    edges = WORK / f'{tag}.edges'
    edges.write_text(''.join(f'{round(t[i] * 1e12)} {int(level[i])}\n' for i in ix))
    return edges, (min(lows) if lows else 0.0)

def rtl(edges, phase_ps, vvp):
    r = subprocess.run(['vvp', '-n', str(vvp), f'+EDGES={edges}', f'+PHASE_PS={phase_ps}'],
                       capture_output=True, text=True, check=True)
    lines = r.stdout.splitlines()
    data = [l.split()[1].lower() for l in lines if l.startswith('BYTE')]
    eof = [l for l in lines if l.startswith('EOF')]
    par = sum(l.startswith('PARITY_ERR') for l in lines)
    return data, eof[0] if len(eof) == 1 else f'jumlah EOF={len(eof)}', par

DESIGNS = {
    'Rev03_lama': dict(rdis=10, c=47, thr=.4, hyst=0),
    'Rev04_baru': dict(rdis=afe.RDIS_K, c=afe.CENV_P, thr=afe.VTH, hyst=afe.HYST),
}
CONDITIONS = [  # nama, jeda_us, drive, faktor_Ct, noise_Vpk
    ('nominal', 2.3, 1, 1, 0), ('jeda2.0', 2.0, 1, 1, 0), ('jeda2.0_drive0.55', 2.0, .55, 1, 0),
    ('jeda2.0_noise0.10', 2.0, 1, 1, .10), ('jeda2.0_Ct1.2', 2.0, 1, 1.2, 0),
]

def main():
    rx_decoder = Path(sys.argv[1]).resolve()
    vvp = WORK / 'tb.vvp'
    subprocess.run(['iverilog', '-g2012', '-o', str(vvp), str(rx_decoder), str(HERE / 'tb_afe_ke_r1.sv')], check=True)
    rows = []
    for dname, design in DESIGNS.items():
        for cname, width, ampl, detune, noise in CONDITIONS:
            for kind in (('REQA', 'SEL', 'SELECT9') if dname == 'Rev04_baru' else ('REQA', 'SEL')):
                bits, expect, short = frame_bits(kind)
                seq = sequences(bits, iso_eof=True)
                tag = f'{dname}_{cname}_{kind}'
                edges, wmin = simulate(tag, design, pause_starts(seq), width, ampl, detune, noise,
                                       T0 + (len(seq) + 1) * afe.BIT)
                for phase_ps in (0, 37000):
                    data, eof, par = rtl(edges, phase_ps, vvp)
                    ok = data == expect and par == 0 and (eof == f'EOF short={int(short)} bits={7 if short else 8}')
                    rows.append([dname, cname, kind, phase_ps // 1000, round(wmin, 3),
                                 round(wmin * 13.56, 1), ' '.join(data) or '-', eof, par,
                                 'LOLOS' if ok else 'GAGAL'])
                    print(*rows[-1])
    with (HERE / 'afe_ke_rtl.csv').open('w', newline='') as f:
        w = csv.writer(f)
        w.writerow(['desain', 'kondisi', 'frame', 'fase_clock_ns', 'jeda_keluar_min_us',
                    'jeda_keluar_min_siklus', 'byte_rtl', 'eof_rtl', 'paritas_error', 'verdict'])
        w.writerows(rows)
    if any(r[-1] != "LOLOS" for r in rows if r[0] == "Rev04_baru"):
        raise SystemExit("Regresi Rev04 gagal")

if __name__ == '__main__':
    main()
