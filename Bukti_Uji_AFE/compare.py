import numpy as np,subprocess as sp,sys,csv,re,time
from pathlib import Path
u=Path('test5/AFE/Rev04/uji_rtl').resolve()
sys.path.insert(0,str(u))
import afe_ke_rtl as rtl
d=Path('ab').resolve()
d.mkdir(exist_ok=True)
versions={'tim':Path('fpga/02_rtl/r1_rx/rx_decoder.sv'),'integrasi':Path('test5/FPGA/02_rtl/r1_rx/rx_decoder.sv')}
for k,path in versions.items():
 sp.run(['iverilog','-g2012','-o',d/(k+'.vvp'),path,u/'tb_afe_ke_r1.sv'],check=True)
def check(tag,edges,kind,case,width):
 bits,exp,short=rtl.frame_bits(kind)
 for k in versions:
  for phase in [0,37000]:
   data,eof,par=rtl.rtl(edges,phase,d/(k+'.vvp'))
   ok=data==exp and par==0 and eof==f'EOF short={int(short)} bits={7 if short else 8}'
   row=[tag,case,kind,phase//1000,k,round(width,4),' '.join(data),eof,par,int(ok)]
   print(*row,flush=True);w.writerow(row);f.flush()
f=open('ab.csv','w');w=csv.writer(f);w.writerow('design,case,frame,phase,rtl,width,data,eof,par,passed'.split(','))
for case,gap,a,k,ct in [('nominal',2.0,1,.12,87.6),('gabung_lemah',2.0,.55,.08,105.12)]:
 for kind in (['REQA','SEL','SELECT9'] if case=='nominal' else ['REQA']):
  seq=rtl.sequences(rtl.frame_bits(kind)[0],True);starts=rtl.pause_starts(seq)
  s=Path('test6/sim/afe06.cir').read_text()
  s=s.replace('a=1 kk=0.12 ct=87.6p',f'a={a} kk={k} ct={ct}p').replace('enable=1','enable=0')
  on='+'.join(f'(u(time-{x:.12g})-u(time-{x+gap*1e-6:.12g}))' for x in starts)
  s=re.sub('(?m)^Bmask .*','Bmask mask 0 V=1-('+on+')',s)
  s=s.replace('46u 0 1n',f'{1e6*(rtl.T0+(len(seq)+1)*rtl.afe.BIT):.3f}u 0 1n')
  s=re.sub('(?m)^wrdata .*','wrdata wave.dat v(pad4)',s)
  (d/'afe06.cir').write_text(s)
  (d/(case+kind+'.cir')).write_text(s)
  (d/'wave.dat').unlink(missing_ok=True)
  sp.run([sys.executable,Path('test6/sim/engine.py').resolve()],cwd=d,stdout=open(d/(case+kind+'.log'),'w'),check=True)
  t,rx=np.loadtxt(d/'wave.dat').T;sel=t>3.5e-6; print('PAD4 min max, t_end',min(rx[sel]),max(rx[sel]),t[-1])
  up=rx>1.65
  ids=np.where((up[:-1]!=up[1:])&(t[1:]>3.5e-6))[0]+1
  e=d/(case+kind+'.edges')
  e.write_text(''.join(f'{round(t[j]*1e12)} {int(up[j])}\n' for j in ids))
  low=rx<=.8;ps=np.where((low[1:]!=low[:-1])&(t[1:]>3.5e-6))[0]+1
  width=min((t[q]-t[p])*1e6 for p,q in zip(ps[::2],ps[1::2])) if len(ps)>1 else 0
  print('edges vs expected',len(ids),len(starts)*2, 'initial',up[sel][0])
  if up[sel][0]:check('Rev06',e,kind,case,width)
for r in csv.DictReader(open(u/'afe_ke_rtl.csv')):
 if r['desain']!='Rev04_baru' or r['fase_clock_ns']!='0':continue
 name='_'.join(r[k] for k in ['desain','kondisi','frame'])
 check('Rev04',u/'kerja'/(name+'.edges'),r['frame'],r['kondisi'],float(r['jeda_keluar_min_us']))
