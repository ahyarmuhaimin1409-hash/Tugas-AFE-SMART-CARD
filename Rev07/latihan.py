from common import *
from lab.oracle import reference,edges,judge,decode
from concurrent.futures import ThreadPoolExecutor
import itertools,argparse
p=argparse.ArgumentParser(description='MODEL latihan, gunakan variasi mentor hanya setelah prediksi disegel.')
p.add_argument('--bits',default='011010');p.add_argument('--prev',choices=['0','1'],default='0')
p.add_argument('--vt',type=float,default=.4);p.add_argument('--vh',type=float,default=.08)
a=p.parse_args()
assert re.fullmatch('[01]{6}',a.bits) and 0<a.vh<a.vt
def pulses(epoch):
 last=int(a.prev);starts=[epoch]
 for j,b in enumerate(map(int,a.bits),1):
  if b or not last:starts.append(epoch+(j+.5*b)*128/13.56)
  last=b
 return starts
def test(job):
 name,ph,noise,amp,ce,ratio,rd,vt,vh,epoch=job
 s=(base/'acuan/RX22.cir').read_text()
 mask='+'.join(f'(u(time-{x:.12f}u)-u(time-{x+2.3:.12f}u))' for x in pulses(epoch))
 s=re.sub('(?m)^Bdrive .*',f'Bdrive drive 0 V={amp}*(1-({mask}))*sin(2*pi*13.56meg*time+{ph}*pi/180)',s)
 s=s.replace('0 47p',f'0 {ce}p').replace('0 10k\nCenv',f'0 {rd}k\nCenv').replace('+0*sin',f'+{noise}*sin').replace('9.18395242188e-11',f'{ratio*91.8395242188}p').replace('Vt=0.4 Vh=0.08',f'Vt={vt} Vh={vh}')
 s=s.replace('tran 5n 43u','tran 5n 76u').replace('RX22.dat','wave.dat')
 t,rf,env,sense,rx=spice(name,s)
 t=t*1e6
 assert t[-1]>75.99
 exp=reference(a.bits,a.prev,epoch)
 obs=edges(t,rx>1.65)
 miss,extra,first,times=judge(exp,obs)
 grid=np.arange(3.5,75.98,.01)
 raw=rx[np.searchsorted(t,grid,'right')-1]>1.65
 sync=np.r_[raw[:2],raw[:-2]]
 bits=decode(grid,sync,a.prev,len(a.bits))
 idle=bool(raw[0] and raw[-1])
 result=not (miss or extra) and bits==a.bits and idle
 ripple=np.ptp(env[(t>=epoch-.75)&(t<epoch-.05)])
 return [name,ph,noise,amp,ce,ratio,rd,vt,vh,epoch,a.prev,a.bits,bits,max(abs(rf)),ripple,vt-vh,vt+vh,*times,miss,extra,first,int(idle),'PASS' if result else 'FAIL'],[(name,x,level) for x,level in obs]
if __name__=='__main__':
 for key in ['RX22','TX01']:
  s=(base/'acuan'/(key+'.cir')).read_text().replace(key+'.dat','wave.dat')
  w=spice(key,s)
  if key=='RX22':
   assert not any(judge([(4+i*64/13.56+d,l) for i in [1,4,7] for d,l in [(0,0),(2.3,1)]],edges(w[0]*1e6,w[-1]>1.65))[:2])
  else:
   assert np.array_equal((w[1]>.5)&(w[2]<.5),w[3]>.5) and max(abs(w[5]/330))>.001
 jobs=[]
 for i,(ph,n,v,c) in enumerate(itertools.product([0,90,180,270],[0,.1],[1,.55],[47,100])):
  for stage,r,vt,vh in [('base',10,.4,.08),('repair',4.7,.50,.12)]:
   jobs.append((f'{stage}{i:02}',ph,n,v,c,1,r,vt,vh,4.2+(i%5)*.29))
 for label,c,ratio,v,vt,vh in [('F1',47,1.15,.55,.4,.08),('F2',100,1,1,a.vt,a.vh)]:
  for stage,r in [('baseline',10),('fault',10),('repair',4.7)]:
   jobs.append((label+'_'+stage,180,0,v,47 if stage=='baseline' else c,1 if stage=='baseline' else ratio,r,.4 if stage=='baseline' else vt,.08 if stage=='baseline' else vh,5.07))
 # Additional stress, preserving detuning and weak input. No forced fault verdict.
 for label,r,vt,vh in [('extra',10,.4,.08),('tuned',4.7,.50,.12)]:
  jobs.append(('stress_'+label,180,.1,.55,100,1.15,r,vt,vh,5.07))
 save('expected.csv','ID edge_us level',[(j[0],x,b) for j in jobs for x,b in reference(a.bits,a.prev,j[-1])])
 with ThreadPoolExecutor(4) as pool:res=list(pool.map(test,jobs))
 save('comparison.csv','ID phase_deg noise_Vpk drive_Vpk Cenv_pF Ct_ratio Rdis_kohm Vt Vh start_us history pattern decoded RF_peak_V ENV_ripple_V fall_V rise_V max_fall_ns max_rise_ns missing_window extra_window first_mismatch_us idle verdict',[r for r,o in res])
 save('observed.csv','ID edge_us level',[v for r,o in res for v in o])
 for prefix in ['base','repair','F1','F2']:
  print(prefix,[(r[0],r[-1]) for r,o in res if r[0].startswith(prefix) and (r[-1]=='FAIL' or prefix.startswith('F'))])
 # Mutations on the nominal training waveform. Check that an invisible pulse cannot pass.
 t,_,_,_,y=np.load(out/'raw/base00.npz')['wave'];t*=1e6
 q=y>1.65
 exp=reference(a.bits,a.prev,jobs[0][-1])
 rows=[]
 for key in ('control','extra','missing','time_shift'):
  z=q.copy();ts=t.copy()
  if key=='extra':z[(t>9.0)&(t<9.1)]=False
  if key=='missing':z[(t>3.5)&(t<9)]=True
  if key=='time_shift':ts+=2.1
  obs=edges(ts,z);miss,extra,first,_=judge(exp,obs)
  grid=np.arange(3.5,75,.01)
  b=decode(grid,z[np.searchsorted(ts,grid,'right')-1],a.prev,6)
  rows.append([key,b,miss,extra,first,int(bool(miss or extra)==(key!='control'))])
 save('mutations.csv','case decoded missing_window extra_window first_us expected_result_seen',rows)
 assert all(r[-1] for r in rows) and rows[1][1]==a.bits
