"""Rev06 - run with python sim/uji.py; requires numpy and ngspice or libngspice."""
import os,sys,re,csv,tempfile,shutil,subprocess,concurrent.futures as cf
from pathlib import Path
import numpy as np
ROOT=Path(__file__).resolve().parent
out=ROOT.parent/'hasil';out.mkdir(exist_ok=True)
src=(ROOT/'afe06.cir').read_text()
cases={
 'nominal':{},'tanpa_TX':{'enable':0},'jeda_2p3':{'gap':'2.3u'},'medan_055':{'a':0.55},'medan_150':{'a':1.5},
 'kopling_008':{'kk':.08}, 'kopling_016':{'kk':.16},'tala_minus20':{'ct':'70.08p'},'tala_plus20':{'ct':'105.12p'},
 'env_minus10':{'ce':'29.7p','rd':4653}, 'env_plus10':{'ce':'36.3p','rd':4747},
 'ce_47':{'ce':'47p'},'cpar_tinggi':{'stray':'6p','scalej':1.4,'cic':'8p'},
 'vdd_rendah':{'vcc':3.15,'v_os':-.0065,'td1':'10n','rtop':'98.576k','rbot':'9.9k','rfeed':'81.675k'},
 'vdd_tinggi':{'vcc':3.45,'v_os':.0065,'td1':'10n','rtop':'96.624k','rbot':'10.1k','rfeed':'83.325k'},
 'gate_berat':{'cgate':'35p','ronfit':.08},
 'medan_055_lambat':{'a':.55,'td1':'10n'},'c1_91p84':{'ct':'91.84p'},'carrier_135625':{'fc':'13.5625meg'},
 'sub_lokal':{'fsub':847656.25},
 'gabung_lemah':{'a':.55,'kk':.08,'ct':'105.12p'},
 'ekstrem_lemah':{'a':.25},'ekstrem_kuat':{'a':4},'galat_C2':{'ce':'1n'}}
cols="waktu_s mask rf_V env_V plus_V ref_V ja4_V ja2_V ja3_V gate_V drain_V load_V ireader_A y_V pad4_V".split()
def edge(t,q,up=False):
 i=np.flatnonzero(np.diff((q>=0).astype(int))==(1 if up else -1))
 return t[i]+(t[i+1]-t[i])*(-q[i])/(q[i+1]-q[i])
def run(item):
 key,p=item;deck=src
 for name,val in p.items():
  deck,n=re.subn('(?m)^([.]param .*?\\b'+re.escape(name)+'=)\\S+',lambda m:m.group(1)+str(val),deck)
  if n!=1:raise ValueError(name)
 with tempfile.TemporaryDirectory() as d:
  Path(d,'afe06.cir').write_text(deck)
  cmd=['ngspice','-b','afe06.cir'] if shutil.which('ngspice') else [sys.executable,str(ROOT/'engine.py')]
  r=subprocess.run(cmd,cwd=d,capture_output=True,text=True,timeout=150)
  log=r.stdout+'\n'+r.stderr
  if key=='nominal':(out/'ngspice.log').write_text(log)
  if r.returncode or not Path(d,'wave.dat').is_file() or 'simulation(s) aborted' in log:raise RuntimeError(key+log[-1700:])
  w=np.loadtxt(Path(d,'wave.dat')).T
 assert len(w)==15 and w[0,-1]>=45.999e-6 and np.isfinite(w).all()
 ts,mask,rf,env,vp,ref,hdr,en,mod,gate,drain,load,ir,y,rx=w
 t=ts*1e6; vdd=float(p.get('vcc',3.3));gap=float(p.get('gap','2u')[:-1])
 fall=edge(t,rx-vdd/2);rise=edge(t,rx-vdd/2,True)
 f=fall[(fall>4)&(fall<30)];u=rise[(rise>4)&(rise<30)]
 good=len(f)==len(u)==3 and all(s<=b<s+gap and s+gap<=z<s+gap+1 for b,z,s in zip(f,u,[6,15,24]))
 width=min(u-f) if good else 0
 # Conservative pulse widths at LVCMOS33 low level
 fl=edge(t,rx-0.8);ul=edge(t,rx-0.8,True)
 fl=fl[(fl>4)&(fl<30)];ul=ul[(ul>4)&(ul<30)]
 low=min(ul-fl) if good and len(ul)==len(fl)==3 else 0
 # Two 5 us windows, intervening disable, including short final pulse.
 expected=(en>vdd/2)&(mod>vdd/2)
 changes=t[np.flatnonzero(np.diff(expected.astype(int))!=0)]
 stable=np.ones(len(t),bool)
 for z in changes:stable &= (t<z-.002)|(t>z+.035)
 truth=np.all(np.where(expected,gate>=2.5,gate<.4)[stable])
 ng=len(edge(t,gate-vdd/2,True))
 im=(load-drain)/330
 on=(gate>=2.5)&(t>32.03); off=(t>37.1)&(t<38.9)
 ipk=max(im[on])*1e3 if np.any(on) else 0.
 loadOK=(ipk>0.1 and ng==10) if p.get('enable',1) else (ng==0 and np.max(gate)<.4)
 within=(np.max(vp)<vdd-.2 and np.min(vp)>-.1 and np.max(drain)<15 and abs(rf).max()<10)
 safe_high=np.all(rx[((t>4)&(t<6))|((t>10)&(t<14))|((t>19)&(t<23))|((t>28)&(t<30))]>=2.0)
 ok=(safe_high and good and low>=1.6 and truth and loadOK and within)
 if key in ('nominal','tanpa_TX'):
  # Resample to a uniform grid for comparison and plots
  tt=np.arange(23000)*2e-9
  data=np.stack([tt]+[np.interp(tt,ts,x) for x in w[1:]],axis=1)
  np.savetxt(out/(key+'.csv'),data,fmt='%.9g',delimiter=',',header=','.join(cols),comments='')
  if key=='nominal':
   with (out/'pulsa.csv').open('w',newline='') as g:
    zz=csv.writer(g);zz.writerow(['ASK_us','jatuh_us','naik_us','lebar50_us','lebar08_us'])
    for s,b,z,j,h in zip([6,15,24],f,u,fl,ul):zz.writerow([s,b,z,z-b,h-j])
    print(key,'Y',min(y),max(y),'gate',min(gate),max(gate),flush=True)
 # simple checkpoint; no claim of protocol compliance
 return [key,' '.join(f'{k}={v}' for k,v in p.items()) or 'default',len(f),len(u),round(width,5),round(low,5),round(float(np.max(abs(rf))),4),round(max(vp),4),round(max(drain),3),ng,int(truth),round(ipk,4),round(np.max(abs(im[off]))*1e3,4),round(np.max(im**2*330)*1e3,3),int(within),int(safe_high),'OK' if ok else 'TINJAU']
if __name__=='__main__':
 with cf.ThreadPoolExecutor(max_workers=4) as pool: rows=list(pool.map(run,cases.items()))
 with (out/'sweep.csv').open('w',newline='') as g:
  wr=csv.writer(g);wr.writerow('kasus variasi turun naik min50_us min08_us RFabs_V VPmax_V VDSmax_V pulsa_G logika_OK Ipos_ON_mA Iabs_OFF_mA P330_puncak_mW batas_OK high_OK status'.split());wr.writerows(rows)
 for x in rows:print(*x)
 a,b=[np.loadtxt(out/(key+'.csv'),delimiter=',',skiprows=1).T for key in ('nominal','tanpa_TX')]
 t=a[0]*1e6;win=(t>32)&(t<44.5)
 delta=(a[12]-b[12])*1000
 with (out/'beda_arus.txt').open('w') as g:
  print('32..44.5 us | selisih i(Lreader), TX normal vs TX dilarang | grid 2 ns',file=g)
  print('peak_abs_mA %.6f\nrms_mA %.6f'%(np.max(abs(delta[win])),np.sqrt(np.mean(delta[win]**2))),file=g)
 # Sample complete low intervals at 128 phase offsets. No HDL or decoding.
 with (out/'fase.csv').open('w',newline='') as g:
  wr=csv.writer(g);wr.writerow(['fase_ns','low1','low2','low3'])
  for k in range(128):
   phase=k/(128*13.5625)
   grid=np.arange(phase,30,1/13.5625)
   sampled=np.interp(grid,t,a[-1])
   wr.writerow([phase*1000]+[int(np.sum((grid>s-1)&(grid<s+4)&(sampled<=.8))) for s in (6,15,24)])
 if rows[0][-1]!='OK' or rows[1][-1]!='OK' or rows[-1][-1]!='TINJAU':sys.exit('Periksa hasil regresi.')
