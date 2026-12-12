from pathlib import Path
import shutil,subprocess,sys,tempfile
import numpy as np
p=Path(__file__).resolve().parents[1]; h=p/'hasil'
subprocess.run([sys.executable,str(p/'xschem/periksa.py')],check=True)
with tempfile.TemporaryDirectory() as d:
 shutil.copy(p/'xschem/cek_pin.cir',Path(d)/'afe07.cir')
 shutil.copy(p/'xschem/rev07.inc',d)
 cmd=['ngspice','-b','afe07.cir'] if shutil.which('ngspice') else [sys.executable,str(p/'sim/engine.py')]
 subprocess.run(cmd,cwd=d,check=True,capture_output=True,timeout=120)
 w=np.loadtxt(Path(d)/'wave.dat').T
a=np.loadtxt(h/'nominal.csv',skiprows=1,delimiter=',').T
assert w[0,-1]>=45.999e-6
def edges(t,v):
 k=np.flatnonzero(np.diff((v>1.65).astype(int)))
 return t[k]+(t[k+1]-t[k])*(1.65-v[k])/(v[k+1]-v[k])
with (h/'cek_skematik.txt').open('w') as f:
 print('Perbandingan pin dari .sch dengan sim/afe07.cir, nominal. Parser label lokal, tanpa GUI Xschem.',file=f)
 for j,net in [(2,'RF'),(3,'ENV'),(4,'VP'),(9,'GATE'),(14,'PAD4')]:
  rms=np.sqrt(np.mean((np.interp(a[0],w[0],w[j])-a[j])**2))
  print(net,'RMS beda (V)',rms,file=f)
  assert rms<.03
  if j in [9,14]:
   e1=edges(w[0],w[j]);e2=edges(a[0],a[j]);assert len(e1)==len(e2)
   dt=max(abs(e1-e2))*1e9
   print('  selisih waktu tepi maksimum (ns)',dt,file=f)
   assert dt<3
 print('OK',file=f)
# Digital waveform for GTKWave. Times in ns, quantized on 2 ns grid.
with (h/'antarmuka.vcd').open('w') as f:
 print('$timescale 1ns $end\n$scope module afe07 $end',file=f)
 sig=[(1,'ASK_ON',.5),(7,'JA2_EN',1.65),(8,'JA3_MOD',1.65),(9,'GATE',1.65),(14,'PAD4_RX',1.65)]
 for i,(_,n,_) in enumerate(sig):print('$var wire 1',chr(65+i),n,'$end',file=f)
 print('$upscope $end\n$enddefinitions $end',file=f)
 old=[None]*len(sig)
 for row in a.T:
  vals=[int(row[j]>th) for j,_,th in sig]
  if vals!=old:
   print('#'+str(round(row[0]*1e9)),file=f)
   for j,v in enumerate(vals):
    if old[j]!=v:print(str(v)+chr(65+j),file=f)
   old=vals
 print('#46000',file=f)
