"""Replay gate trace from tb_demo +TRACE into the Rev04 TX01 nominal load model."""
from pathlib import Path
import subprocess, sys
import numpy as np
from afe_ke_rtl import afe, WORK

trace = np.atleast_2d(np.loadtxt(sys.argv[1]))
t0 = trace[trace[:, 1] == 1, 0][0]*1e-12
points, old = ['0 0'], 0
for ps,en,mod in trace:
    val = int(en and mod)
    if val != old:
        t = ps*1e-12-t0+6e-6
        points.extend([f'{t-1e-10:.12g} {old}', f'{t:.12g} {val}'])
        old = val
# Mirror TX01 passives and switch exactly. Allow a 6 us RF startup.
base = (afe.SRC/'TX01.cir').read_text()
deck = base.split('Barm ')[0]+'Vgate gate 0 PWL(\n+ '+'\n+ '.join(points)+'\n+ )\n'
deck += 'Smod '+base.split('Smod ',1)[1].split('.control')[0]
deck += '.control\nset wr_singlescale\nset numdgt=10\ntran 2n 200u 0 2n\nwrdata atqa_current.dat i(Lreader)\n.endc\n.end\n'
p=WORK/'atqa_coil.cir'
p.write_text(deck)
out=WORK/'atqa_current.dat'
out.unlink(missing_ok=True)
subprocess.run([sys.executable, str(afe.SRC/'engine.py'), str(p)],cwd=WORK,check=True,stdout=subprocess.DEVNULL)
t,cur=np.loadtxt(out).T
# Per carrier-cycle RMS, then compare ripple inside each Manchester half.
def ripple(first):
    starts=first+np.arange(12,58)*afe.T
    samples=starts[:,None]+np.arange(32)*afe.T/32
    rms=np.sqrt(np.mean(np.interp(samples,t,cur)**2,axis=1))
    return np.std(rms)
bits=[]
for i in range(18):
    start=6e-6+(1+i)*afe.BIT
    a,b=ripple(start),ripple(start+afe.BIT/2)
    if max(a,b)<3*max(min(a,b),1e-12): raise SystemExit(f'modulasi ambigu pada bit {i}')
    bits.append(int(a>b))
data=[]
for pos in (0,9):
    word=bits[pos:pos+9]
    if sum(word)%2!=1: raise SystemExit('paritas salah')
    data.append(sum(b<<i for i,b in enumerate(word[:8])))
print('ATQA dari i(Lreader):', bytes(data).hex(' '))
if data != [4,0]: raise SystemExit('ATQA salah')
