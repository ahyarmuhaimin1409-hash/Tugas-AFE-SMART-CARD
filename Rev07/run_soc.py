from common import *
from integrasi.stimulus import frame_bits,sequences,pause_starts
from concurrent.futures import ThreadPoolExecutor
root=base/'integrasi/FPGA'
def play():
 with tempfile.TemporaryDirectory() as tmp:
  for f in (root/'05_fpga/mem').glob('fw_picc_lane*.mem'):shutil.copy(f,tmp)
  r=subprocess.run([root/f'obj_8051_{adv}/Vtb_afe_8051','+EDGES='+str(out/'three.edges')],cwd=tmp,capture_output=True,text=True,timeout=100)
  (out/f'soc{adv}.log').write_text(r.stdout+r.stderr)
  if r.returncode or 'SOC-SIM TESTS PASSED' not in r.stdout or '[FAIL]' in r.stdout:raise RuntimeError('SOC failure')
  shutil.copy(Path(tmp)/'soc.csv',out/f'soc{adv}.csv')
def measure(job):
 kind,origin,bound,n=job
 start=origin<=T; use=start&(T<bound)
 def first(signal):
  ids=np.where(use&(signal==1))[0]
  if not len(ids):raise ValueError(kind)
  return T[ids[0]]
 en,mod=data[6:8]
 tick=first(en*mod)
 # First 28 us of the actual response, 8 us of carrier prior to the first high.
 offset=tick-8
 def pwl(sig):
  ids=np.where((np.diff(sig)!=0)&(T[1:]>=offset)&(T[1:]<tick+28))[0]+1
  points=['0 0']
  for j in ids:points.extend([f'{T[j]-offset:.9f}u {3.3*sig[j-1]}',f'{T[j]-offset+.003:.9f}u {3.3*sig[j]}'])
  return 'PWL('+' '.join(points)+')'
 s=re.sub('(?m)^Ven .*','Ven pad2 0 '+pwl(en),src)
 s=re.sub('(?m)^Vmod .*','Vmod pad3 0 '+pwl(mod),s)
 s=re.sub('(?m)^Bmask .*','Bmask mask 0 V=1',s)
 s=s.replace('fc*time)',f'fc*(time+{offset-origin:.9f}u))')
 t,a,b,g,load,drain=spice(f'soc{adv}_TX_'+kind,deck(s,36,'v(ja2) v(ja3) v(gate) v(load) v(drain)'))
 t=t*1e6+offset
 current=(load-drain)/330*1000
 gate=t[g>=2.5][0]; ton=t[(t>=tick)&(current>=1)][0]
 ref=origin+pause_starts(sequences(frame_bits(kind)[0],True))[-1]*1e6+2
 rx=T[(T<first(data[3]))&use&(data[1]==0)][-1]+np.median(np.diff(T))
 safe=(not np.any(g[t<tick-.001]>.4)) and (first(data[5])<=tick) and (first(data[4])<=tick) and not np.any(data[8,use]==0)
 expected=(a>1.65)&(b>1.65);stable=t>offset+3
 for q in t[1:][np.diff(expected)]:stable&=((t<q-.002)|(t>q+.035))
 ok=safe and np.all(np.where(expected,g>=2.5,g<.4)[stable]) and ton>=tick and np.any((g>=2.5)&(current>=1))
 return [kind,n,ref,rx,first(data[3]),first(data[4]),first(data[5]),tick,gate,ton,(ton-tick)*1e3,(ton-gate)*1e3,(ton-ref)*13.56-n,max(current),int(ok)]
if __name__=='__main__':
 for adv in (0,5):
  play()
  data=np.loadtxt(out/f'soc{adv}.csv',skiprows=1,delimiter=',').T
  T=data[0]/1e6
  with ThreadPoolExecutor(3) as pool:
   rows=list(pool.map(measure,[('REQA',0,550,1172),('SEL',550,1400,1172),('SELECT9',1400,4000,1236)]))
  save(f'timing_soc{adv}.csv','frame anchor end_ASK_us RX_high_sample_us EOF_pulse_us arm_us permit_us first_mod_us gate_2V5_us load_1mA_us logic_load_ns load_minus_gate2V5_ns load_minus_target_cycles peak_mA logic_current_ok',rows)
  print(rows)
  assert all(r[-1] for r in rows)
