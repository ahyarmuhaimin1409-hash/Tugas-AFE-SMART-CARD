"""ngspice in an isolated directory. Keep exact inputs, log and compressed numeric samples."""
from pathlib import Path
import numpy as np
import tempfile,subprocess,sys,csv,shutil,re,os
base=Path(__file__).resolve().parent
out=base/'hasil'
out.mkdir(exist_ok=True)
src=(base/'sim/afe07.cir').read_text()
def save(name,head,rows):
 with (out/name).open('w',newline='') as f:
  w=csv.writer(f,lineterminator='\n'); w.writerow(head.split());w.writerows(rows)
def param(s,**par):
 for k,v in par.items():
  s,n=re.subn('(?m)^([.]param .*?\\b'+k+'=)\\S+',lambda m:m[1]+str(v),s)
  assert n==1,k
 return s
def deck(s,stop,nodes):
 return s.split('.control')[0]+f""".control
set wr_singlescale
set numdgt=10
tran 2n {stop:.12g}u 0 1n
wrdata wave.dat {nodes}
.endc
.end
"""
def spice(name,s,keep=True):
 dest=out/'raw';dest.mkdir(exist_ok=True)
 (dest/(name+'.cir')).write_text(s)
 with tempfile.TemporaryDirectory() as tmp:
  p=Path(tmp)
  (p/'afe07.cir').write_text(s)
  command=['ngspice','-b','afe07.cir'] if shutil.which('ngspice') else [sys.executable,str(base/'sim/engine.py')]
  r=subprocess.run(command,cwd=p,capture_output=True,text=True,timeout=450)
  log=r.stdout+r.stderr
  (dest/(name+'.log')).write_text('exit='+str(r.returncode)+'\n'+log)
  if r.returncode or 'aborted' in log.lower() or not (p/'wave.dat').is_file():raise RuntimeError(name)
  a=np.loadtxt(p/'wave.dat').T
  if not np.isfinite(a).all() or np.any(np.diff(a[0])<0):raise ValueError(name)
  stop=re.search(r'(?m)^tran 2n ([\d.]+)u',s)
  if stop and a[0,-1]<float(stop[1])*1e-6-1e-12:raise ValueError('short '+name)
  if keep:np.savez_compressed(dest/(name+'.npz'),wave=a)
  return a
