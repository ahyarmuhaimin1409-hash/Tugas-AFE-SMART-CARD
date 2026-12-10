"""Dari folder mana pun: python Rev02/run_revision.py. Python, numpy, libngspice."""
from pathlib import Path
import sys, csv, subprocess, tempfile, hashlib, itertools
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from rf_oracle import GOLD, inspect_edges, decode_capture
HERE=Path(__file__).resolve().parent
SRC=HERE.parent/'Sumber_AFE'/'source'
OUT=HERE/'hasil'
OUT.mkdir(exist_ok=True)
for name in ('decks','logs'):
    (OUT/name).mkdir(exist_ok=True)
def save(name,header,rows):
    with (OUT/name).open('w',newline='') as f:
        w=csv.writer(f);w.writerow(header.split(','));w.writerows(rows)
def deck(case):
    return (SRC/(case+'.cir')).read_text()
def spice(name,template,old):
    source=OUT/'decks'/(name+'.cir')
    source.write_text(template.replace(old+'.dat','wave.dat'))
    with tempfile.TemporaryDirectory() as tmp:
        proc=subprocess.run([sys.executable,str(SRC/'engine.py'),str(source)],cwd=tmp,capture_output=True,text=True)
        log=proc.stdout+proc.stderr
        (OUT/'logs'/(name+'.log')).write_text('exit='+str(proc.returncode)+'\n'+log)
        proc.check_returncode()
        if 'aborted' in log.lower(): raise RuntimeError(name)
        return np.loadtxt(Path(tmp)/'wave.dat').T
def ac(args):
    k,loss,probe,ratio=args
    name=f'AC_{k}_{loss}_{probe}_{ratio}'
    ct=91.8395242188*ratio+probe
    template=deck('AC01').replace('0.12',str(k)).replace('tcoil rf 5',f'tcoil rf {loss}').replace('9.18395242188e-11',f'{ct}p')
    f,amp=spice(name,template,'AC01')
    w=2*np.pi*f
    z=1/(1/10000+1j*w*ct*1e-12)
    z1=26+1j*w*1e-6+1/(1j*w*137.759286328e-12)
    z2=loss+1j*w*1.5e-6+z
    m=k*np.sqrt(1.5)*1e-6
    py=abs(1j*w*m*z/(z1*z2+(w*m)**2))
    peak=np.argmax(amp)
    cut=amp[peak]/np.sqrt(2)
    lo=np.interp(cut,amp[:peak+1],f[:peak+1]);hi=np.interp(cut,amp[peak:][::-1],f[peak:][::-1])
    return [name,k,loss,probe,ratio,1/(2*np.pi*np.sqrt(1.5e-6*ct*1e-12))/1e6,f[py.argmax()]/1e6,f[peak]/1e6,(hi-lo)/1e6,f[peak]/(hi-lo),max(abs(amp-py))]
def rx(args):
    phase,noise,drive,c,ratio=args
    name=f'RX_{phase}_{noise}_{drive}_{c}_{ratio}'
    template=deck('RX22').replace('+180*pi',f'+{phase}*pi').replace(')+0*sin',f')+{noise}*sin').replace('V=1*',f'V={drive}*').replace('0 47p',f'0 {c}p').replace('9.18395242188e-11',f'{91.8395242188*ratio}p')
    t,rf,env,sense,y=spice(name,template,'RX22')
    t=t*1e6;pin=y>1.65
    verdict,div=inspect_edges(t,pin)
    indices=np.flatnonzero(pin[1:]!=pin[:-1])+1
    edge=t[indices[t[indices]>3.5]]
    intervals=[edge[::2]-GOLD,edge[1::2]-GOLD-2.3] if verdict=='PASS' else [[],[]]
    grid=np.arange(0,42.99,.01)
    idx=np.maximum(0,np.searchsorted(t,grid,'right')-1)
    sync=np.r_[False,False,pin[idx][:-2]]
    if phase==180 and noise==0 and c==47 and drive==.55 and ratio==1.2:
        save('trace_combined.csv','us,rf_V,env_V,rx_pin,sync2',zip(grid,rf[idx],env[idx],pin[idx].astype(int),sync.astype(int)))
    steady=env[(t>7)&(t<8)]
    return [name,*args,verdict,div,len(edge),*(max(v)*1000 if len(v) else '' for v in intervals),np.ptp(steady)]
def tx(args):
    r,ron,k=args
    name=f'TX_{r}_{ron}_{k}'
    template=deck('TX01').replace('0 330',f'0 {r}').replace('Ron=2 ',f'Ron={ron} ').replace('0.12',str(k))
    t,req,rst,gate,rf,v,reader=spice(name,template,'TX01')
    i=v/r
    rms=np.sqrt(np.sum(np.diff(t)*(i[:-1]**2+i[1:]**2)/2)/(t[-1]-t[0]))
    return [name,r,ron,k,t[0]*1e6,t[-1]*1e6,max(abs(v)),max(abs(i))*1000,rms*1000,rms**2*r*1000,max(i*i)*r*1000,max(abs(rf-v))]
def framed(args):
    n,bits,prev=args
    offset=4+.23*n
    slot=128/13.56
    pauses=[offset]
    last=prev
    for i,b in enumerate(bits):
        if b=='1' or last==0: pauses.append(offset+(1+i+.5*int(b))*slot)
        last=int(b)
    expr='+'.join(f'(u(time-{s}u)-u(time-{s+2.3}u))' for s in pauses)
    lines=deck('RX22').splitlines()
    lines[1]=f'Bdrive drive 0 V=(1-({expr}))*sin(2*pi*13.56meg*time)'
    lines=[s.replace('43u',f'{offset+(len(bits)+1)*slot+2}u') for s in lines]
    t,rf,env,sense,y=spice('FRAME'+str(n),'\n'.join(lines)+'\n','RX22')
    grid=np.arange(3.5,t[-1]*1e6,.01)
    pin=y[np.searchsorted(t,grid*1e-6,'right')-1]>1.65
    sync=np.r_[pin[:2],pin[:-2]]
    recovered,status=decode_capture(grid,sync,prev,len(bits))
    return [n,bits,prev,offset,' '.join(f'{x:.3f}' for x in pauses),recovered,status,'PASS' if recovered==bits and status=='valid' else 'FAIL']
def batch(fn,args,file,header):
    with ThreadPoolExecutor(4) as pool: save(file,header,pool.map(fn,args))
if __name__=='__main__':
    batch(ac,itertools.product([.08,.12,.18],[3,5,9],[0,10],[1,1.2]),'matching.csv','ID,k,Rtag_ohm,Cprobe_pF,Ct_ratio,ideal_MHz,python_MHz,spice_MHz,BW_MHz,Q,max_gain_delta')
    batch(rx,itertools.product([0,90,180,270],[0,.1],[1,.55],[47,100],[1,1.2]),'rx_sweep.csv','ID,phase_deg,noise_Vpk,drive_Vpk,Cenv_pF,Ct_ratio,edge_verdict,first_divergence_us,edges,max_fall_ns,max_rise_ns,env_pp_7to8us_V')
    batch(tx,itertools.product([165,330,680],[2,10],[.08,.12,.18]),'load.csv','ID,Rload_ohm,Ron_ohm,k,from_us,to_us,Vload_pk,Ipk_mA,Irms_mA,Pavg_mW,Ppk_mW,Vswitch_pk')
    cases=['0000','1111','1001','0101','0011','1100','0110','1010','0001','1110']
    batch(framed,[(i,b,i%2) for i,b in enumerate(cases)],'frames.csv','ID,expected,previous,offset_us,stim_pauses_us,decoded,status,verdict')
