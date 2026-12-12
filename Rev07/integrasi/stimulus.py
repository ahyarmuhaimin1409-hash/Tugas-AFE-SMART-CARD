"""Pola frame dan parser Icarus dari integrasi Rev05."""
import subprocess
T0=4e-6
BIT=128/13.56e6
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
        if s == 'Z': starts.append(T0 + i * BIT)
        if s == 'X': starts.append(T0 + (i + .5) * BIT)
    return starts

def rtl(edges, phase_ps, vvp):
    r = subprocess.run(['vvp', '-n', str(vvp), f'+EDGES={edges}', f'+PHASE_PS={phase_ps}'],
                       capture_output=True, text=True, check=True)
    lines = r.stdout.splitlines()
    data = [l.split()[1].lower() for l in lines if l.startswith('BYTE')]
    eof = [l for l in lines if l.startswith('EOF')]
    par = sum(l.startswith('PARITY_ERR') for l in lines)
    return data, eof[0] if len(eof) == 1 else f'jumlah EOF={len(eof)}', par

