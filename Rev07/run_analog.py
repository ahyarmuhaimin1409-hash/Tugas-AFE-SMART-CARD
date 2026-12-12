from common import *
from itertools import product
from concurrent.futures import ThreadPoolExecutor
def ac(vals):
 L,ratio,k,r,probe=vals
 ct=91.8395242188*ratio+probe
 s=(base/'acuan/AC01.cir').read_text().replace('1.5u',f'{L}u').replace('9.18395242188e-11',f'{ct}p').replace('Ltag 0.12',f'Ltag {k}').replace('tcoil rf 5',f'tcoil rf {r}').replace('AC01.dat','wave.dat')
 f,g=spice('ac_'+'_'.join(map(str,vals)),s,False)
 w=2*np.pi*f;z=1/(.0001+1j*w*ct*1e-12)
 m=k*np.sqrt(L)*1e-6
 py=abs(1j*w*m*z/((26+1j*w*1e-6+1/(1j*w*137.759286328e-12))*(r+1j*w*L*1e-6+z)+(w*m)**2))
 i=g.argmax();g3=g[i]/np.sqrt(2)
 assert g[0]<g3 and g[-1]<g3
 lo=np.interp(g3,g[:i+1],f[:i+1]);hi=np.interp(g3,g[i:][::-1],f[i:][::-1])
 return [*vals,1/(2*np.pi*np.sqrt(L*ct*1e-18))/1e6,f[py.argmax()]/1e6,f[i]/1e6,(hi-lo)/1e6,f[i]/(hi-lo),max(abs(py-g)),int(abs(f[i]-f[py.argmax()])<=12500)]
def power(params):
 key,a,k,ct=params
 s=param(src,a=a,kk=k,ct=ct).replace('MQ1 drain gate','Vsen drain md 0\nMQ1 md gate').replace('D4 rf mid','Vlim rf lp 0\nD4 lp mid')
 t,rf,gate,vd,vl,iq,ilim=spice('daya_'+key,deck(s,46,'v(rf) v(gate) v(drain) v(load) i(Vsen) i(Vlim)'))
 def stats(cur,v):
  p=cur*v
  def avg(x):return np.trapezoid(x[mask],t[mask])/(t[mask][-1]-t[mask][0])
  return [np.max(abs(cur[mask]))*1000,1000*np.sqrt(avg(cur**2)),avg(p)*1000,max(p[mask])*1000,max(abs(v[mask]))]
 res=[]
 for start,end in [(0,46),(32,44.5)]:
  mask=(t>=start*1e-6)&(t<=end*1e-6)
  for n,i,v in [('R12',(vl-vd)/330,vl-vd),('Q1_channel',iq,vd),('D4_D5',ilim,rf)]:res.append([key,n,start,end,*stats(i,v)])
 return res
def ramp(mod):
 s=src.replace('Vdd vdd 0 {vcc}','Vdd vdd 0 PWL(0 0 1u 0 6u 3.3 32u 3.3 37u 0)')
 s=re.sub('(?m)^Ven .*','Ven pad2 0 0',s)
 s=re.sub('(?m)^Vmod .*','Vmod pad3 0 '+('0' if not mod else 'PULSE(0 3.3 9u 3n 3n 0.58u 1.18u)'),s)
 s=s.replace('a*v(mask)','a*(u(time-8u)-u(time-30u))*v(mask)')
 t,v,rf,y,g,i=spice('ramp_'+str(mod),deck(s,45,'v(vdd) v(rf) v(pad4) v(gate) i(Vdd)'))
 return [mod,max(g),max(abs(i))*1000,max(rf[t>37e-6]),int(max(g)<.4)]
if __name__=='__main__':
 with ThreadPoolExecutor(4) as pool:
  rows=list(pool.map(ac,product([1.35,1.5,1.65],[1,1.2],[.08,.12,.18],[3,5,9],[0,10])))
  save('matching.csv','L_uH Ct_ratio k Rtag_ohm probe_pF ideal_MHz python_MHz SPICE_MHz BW_MHz Q max_gain_error match',rows)
  assert len(rows)==108 and all(r[-1] for r in rows)
  rows=sum(pool.map(power,[('nominal',1,.12,'87.6p'),('lemah',.55,.08,'105.12p'),('kuat',4,.12,'87.6p')]),[])
  save('daya.csv','case element start_us end_us Iabs_pk_mA Irms_mA Pavg_mW Pmax_mW Vabs_pk_V',rows)
  rows=list(pool.map(ramp,[0,1]))
  save('ramp.csv','mod_toggle gate_max_V abs_Isupply_peak_mA RFmax_off_V inhibit_ok',rows)
  assert all(r[-1] for r in rows)
 print('AC 108, daya 18, ramp 2')
