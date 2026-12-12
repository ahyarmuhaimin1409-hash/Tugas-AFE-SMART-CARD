from common import *
from lab.oracle import deadline_ps
from itertools import product
from concurrent.futures import ThreadPoolExecutor
modes=['nominal','early','late','bypass_high','reset_high','reset_low','no_req','withdraw']
def trial(job):
 n,o,m=job
 key=f'FDT_{n}_{o}_{m}'
 result=subprocess.run(['vvp','-n',out/'fdt.vvp',f'+N={n}',f'+O={o}',f'+M={m}'],timeout=10,capture_output=True,text=True,check=True)
 z=np.array([list(map(int,x.split())) for x in result.stdout.splitlines() if re.fullmatch(r'\d+( [01]){6}',x)])
 z=np.unique(z,axis=0)
 np.savetxt(out/'raw'/(key+'.txt'),z,fmt='%d',header='ns eof permit req sub reset gate')
 t,e,p,q,b,r,g=z.T
 eof=t[e==1][0]+5
 goal=float(deadline_ps(int(eof),n))/1e3
 permit=t[p==1][0]
 gate=t[g==1][0] if any(g) else None
 logic=(g==(q&b&p&(1-r))).all()
 if m in [3,4,5]:
  check=(r==1)&(t>permit)
  assert check.any() and b[check][0]==(m!=5)
 ok=logic and 0<=permit-goal<=10 and ((m==6 and gate is None) or (m!=6 and gate is not None and gate>=goal))
 # Recorded output drives JA2, with JA3 held high, to observe the response at R12.
 zero=permit-8000
 seq=['0 0'];last=0
 for x,v in zip(t,g):
  if v!=last:
   seq.extend([f'{x-zero}n {last*3.3}',f'{x-zero+3}n {v*3.3}']); last=v
 s=re.sub('(?m)^Bmask .*','Bmask mask 0 V=1',src)
 s=re.sub('(?m)^Vmod .*','Vmod pad3 0 3.3',s)
 s=re.sub('(?m)^Ven .*','Ven pad2 0 PWL('+' '.join(seq+['10500n '+str(3.3*last)])+')',s)
 s=s.replace('fc*time)',f'fc*(time+{zero}n))')
 a,v,vl,vd=spice(key,deck(s,9.55,'v(gate) v(load) v(drain)'))
 ts=a*1e9+zero; i=(vl-vd)*1000/330
 drive=v>=2.5; active=(ts>=permit)&(i>=1)
 tg=ts[drive][0] if any(drive) else None
 tl=ts[active][0] if any(active) else None
 inhibit=None
 if m in (3,4,5,7):
  event=permit+{3:200,4:200,5:750,7:100}[m]
  inhibit=max(v[ts>event+35])
 ok=ok and ((m==6 and max(v)<.4 and max(i)<1) or (m!=6 and tl is not None and tg is not None and tg>=goal and np.any(drive&(i>=1)))) and (inhibit is None or inhibit<.4)
 return [key,n,modes[m],eof,goal,permit,permit-goal,gate,tg,tl,None if tl is None else tl-gate,None if tl is None else tl-tg,inhibit,'PASS' if ok else 'FAIL',int(ok==(m not in (1,2,3)))]
if __name__=='__main__':
 subprocess.run(['iverilog','-g2012','-s','tb','-o',out/'fdt.vvp',base/'lab/fdt.sv'],check=True)
 with ThreadPoolExecutor(4) as pool:rows=list(pool.map(trial,product([1172,1236],[321,1459],range(8))))
 save('timing_budget.csv','ID cycles mode EOF_ns target_ns permit_ns err_ns logic_ns gate_ns load_ns logic_load_ns load_minus_gate2V5_ns max_inhibit_V DUT expected_result_seen',rows)
 assert all(r[-1] for r in rows)
 print('32/32 expected results incl. early/late/reset bypass')
