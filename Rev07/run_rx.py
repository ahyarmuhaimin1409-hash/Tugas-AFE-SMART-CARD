from common import *
from integrasi.stimulus import sequences, frame_bits, pause_starts, rtl
from concurrent.futures import ThreadPoolExecutor
from itertools import product
target=base/'integrasi/FPGA'
cases={'nominal':{},'lemah':dict(a=.55,kk=.08,ct='105.12p'),'detune':dict(ct='105.12p'),'kuat':dict(a=4),'probe':dict(stray='11p')}
frames=['REQA','SEL','SELECT9']
def make(job):
 case,kind=job
 name=case+'_'+kind
 bits,exp,short=frame_bits(kind)
 starts=np.array(pause_starts(sequences(bits,True)))
 mask='+'.join(f'(u(time-{s:.12g})-u(time-{s+2e-6:.12g}))' for s in starts)
 circuit=param(src,enable=0,**cases[case])
 circuit=re.sub('(?m)^Bmask .*','Bmask mask 0 V=1-('+mask+')',circuit)
 t,y=spice(name,deck(circuit,starts[-1]*1e6+8,'v(pad4)'),False)
 idle=y[np.searchsorted(t,3.5e-6)]>=2
 ids=np.where((np.diff(y>1.65))&(t[1:]>3.5e-6))[0]+1
 path=out/(name+'.edges')
 path.write_text(''.join(f'{round(t[j]*1e12)} {int(y[j]>1.65)}\n' for j in ids))
 q=np.where((np.diff(y<=.8))&(t[1:]>3.5e-6))[0]+1
 expected=np.column_stack((starts,starts+2e-6)).ravel()
 width=np.min(t[q[1::2]]-t[q[::2]])*1e6 if len(q)==len(expected) else 0
 valid=idle and len(ids)==len(expected) and np.all((t[ids]-expected>=-50e-9)&(t[ids]-expected<=1.8e-6)) and width>=1.6 and y[-1]>=2
 rows=[]
 for version in ['R1_lama','R1_Rev05']:
  for phase in (0,37000):
   data,eof,par=rtl(path,phase,out/(version+'.vvp'))
   ok=data==exp and eof==f'EOF short={int(short)} bits={7 if short else 8}' and par==0
   rows.append([case,kind,version,phase//1000,len(expected),len(ids),round(width,4),int(valid),' '.join(data),eof,par,int(ok),int(ok and valid)])
 print(name,valid,rows[-1][-1],flush=True)
 return rows
if __name__=='__main__':
 for ver,decoder in [('R1_lama',base/'acuan/r1_lama.sv'),('R1_Rev05',target/'02_rtl/r1_rx/rx_decoder.sv')]:
  subprocess.run(['iverilog','-g2012','-o',out/(ver+'.vvp'),decoder,base/'integrasi/tb_afe_ke_r1.sv'],check=True)
 with ThreadPoolExecutor(4) as pool:
  rows=sum(pool.map(make,product(cases,frames)),[])
 save('integrasi.csv','case frame decoder phase_ns expected_edges measured_edges low08_us analog_ok data eof parity_errors decoder_ok both_ok',rows)
 with (out/'three.edges').open('w') as f:
  for frame,offset in zip(frames,[0,550000000,1400000000]):
   for r in (out/('nominal_'+frame+'.edges')).read_text().splitlines():
    t,b=r.split();print(int(t)+offset,b,file=f)
 for version in ('R1_lama','R1_Rev05'):
  print(version,sum(r[-1] for r in rows if r[2]==version),'/ 30')
 if not all(r[-1] for r in rows if r[2]=='R1_Rev05' and r[0]=='nominal'):raise ValueError('Nominal RX')
