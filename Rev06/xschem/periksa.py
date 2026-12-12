"""Minimal connectivity check for this label-based sheet (not a general Xschem parser)."""
from pathlib import Path
import re,sys,os
os.chdir(Path(__file__).resolve().parent)
sch=Path('AFE_Rev06.sch').read_text()
labels={(int(x),int(y)):n for x,y,n in re.findall(r'lab_pin.sym\} (\d+) (\d+) 0 [01] \{name=p\d+ lab=(\w+)\}',sch)}
out=['Rev06 - netlist from labeled pins']
for f,x,y,name,val in re.findall(r'C \{(\w+\.sym)\} (\d+) (\d+) 0 0 \{name=(\w+) value=([^}]+)\}',sch):
 pins=[]
 for line in Path(f).read_text().splitlines():
  if not line.startswith('B 5 '):continue
  a,b,c,d=map(float,line.split()[2:6])
  pins.append(labels[(int(x)+(a+c)/2,int(y)+(b+d)/2)])
 out.append(' '.join([name]+pins+[val]))
assert len(out)==30, len(out)
Path('cek_pin.cir').write_text('\n'.join(out+['.include rev06.inc','.end'])+'\n')
print('29 instans terbaca. Netlist uji ada di cek_pin.cir')
