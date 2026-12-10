"""Generate and run reproducible AFE experiments. Run from any directory."""
from pathlib import Path
import csv, subprocess, sys
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
SRC, OUT = ROOT/'source', ROOT/'results'
OUT.mkdir(exist_ok=True)
FC=13.56e6
T=1/FC
BIT=128*T
CT=1/((2*np.pi*FC)**2*1.5e-6)
CR=1/((2*np.pi*FC)**2*1e-6)
BITS=[1,0,0,1]
# Rev04: detektor dipercepat + komparator Schmitt agar jeda keluar >= 1,6 us (>= 22 siklus Fc)
# pada jeda masuk 2,0 us. Lama: Rdis 10k, Cenv 47p, Vt 0,4 V tanpa histeresis.
RDIS_K=4.7   # kohm
CENV_P=33    # pF
VTH=0.8      # V, titik tengah Schmitt
HYST=0.2     # V setengah histeresis: naik di 1,0 V, turun di 0,6 V
# Independent table of expected pause positions for X,Y,Z,X.
GOLD=np.array([4e-6+BIT/2,4e-6+2*BIT,4e-6+3.5*BIT])
def table(name,header,rows):
    with (OUT/name).open('w',newline='') as f:
        w=csv.writer(f); w.writerow(header); w.writerows(rows)
def generate_pauses():
    last=0; starts=[]
    for i,bit in enumerate(BITS):
        if bit or last==0: starts.append(4e-6+(i+0.5*bit)*BIT)
        last=bit
    return starts

def rfcore(ct):
    return f"""Rdriver drive primary 25
Creader primary pr {CR:.12g}
Rreader pr pcoil 1
Lreader pcoil 0 1u
Ltag tcoil 0 1.5u
Klink Lreader Ltag 0.12
Rtag tcoil rf 5
Ctune rf 0 {ct:.12g}
Rloss rf 0 10k"""
def detector(c):
    return f"""Denv rf env Dsch
.model Dsch D(Is=2u N=1.06 Rs=3 Cjo=2p)
Rdis env 0 {RDIS_K}k
Cenv env 0 {c}p"""
def gate(time,starts,width):
    return '+'.join(f'(u({time}-{s:.12g})-u({time}-{s+width:.12g}))' for s in starts) or '0'
def simulate(id,lines,vectors,kind='tran 5n 43u 0 2n'):
    deck=SRC/(id+'.cir'); name=id+'.dat'
    deck.write_text('* '+id+' | Educational AFE model\n'+lines+'\n.control\nset wr_singlescale\nset numdgt=10\n'+kind+'\nwrdata '+name+' '+' '.join(vectors)+'\n.endc\n.end\n')
    r=subprocess.run([sys.executable,str(SRC/'engine.py'),str(deck)],cwd=OUT,capture_output=True,text=True,check=True)
    (OUT/(id+'.log')).write_text(r.stdout+r.stderr)
    return np.loadtxt(OUT/name).T
def rx(id,phase=0,noise=0,thr=VTH,c=CENV_P,detune=1,jitter=0,clip=9,invert=False,ampl=1,width=2.3,hyst=HYST,alt=0):
    starts=np.array(generate_pauses())+jitter*1e-6+alt*1e-6*np.array([1,-1,1])
    # Deterministic injected disturbance is applied at comparator input only.
    on=gate('time',starts,width*1e-6)
    lines=f"""Bdrive drive 0 V={ampl}*(1-({on}))*sin(2*pi*13.56meg*time+{phase}*pi/180)
{rfcore(CT*detune)}
{detector(c)}
Bsense sense 0 V=min(v(env),{clip})+{noise}*sin(2*pi*2meg*time)
Brx rx 0 V=3.3*u({-1 if invert else 1}*(v(sense)-{thr}))"""
    if hyst:
        lines=lines[:lines.index('Brx rx')]+f"""Vlogic rail 0 3.3
Srx rail rx {'0 sense' if invert else 'sense 0'} hcmp
.model hcmp SW(Ron=1 Roff=1e9 Vt={-thr if invert else thr} Vh={hyst})
Rout rx 0 100k"""
    t,rf,e,sense,y=simulate(id,lines,['v(rf)','v(env)','v(sense)','v(rx)'])
    level=y>1.65; falls=t[1:][level[:-1]&~level[1:]]; rises=t[1:][~level[:-1]&level[1:]]
    # Exclude startup, require exactly one falling and rising edge in each window.
    falls=falls[falls>3.5e-6]; rises=rises[rises>3.5e-6]
    matched=[]; release=[]; missed=0
    for start in GOLD:
        f=falls[(falls>=start-.05e-6)&(falls<=start+1.8e-6)]
        r=rises[(rises>=start+width*1e-6-.05e-6)&(rises<=start+width*1e-6+1.8e-6)]
        if len(f): matched.append((f[0]-start)*1e9)
        if len(r): release.append((r[0]-start-width*1e-6)*1e9)
        if not len(f) or not len(r): missed+=1
    excess=len(falls)+len(rises)-len(matched)-len(release)
    # Decode using independent mid-slot and start-slot samples within a pause.
    got=[]
    for i in range(4):
        at=4e-6+i*BIT
        mid=np.interp(at+BIT/2+1.6e-6,t,y)<1.65
        first=np.interp(at+1.6e-6,t,y)<1.65
        expected_first=(i>0 and got[-1]=='0') if i else True
        got.append('1' if mid and not first else '0' if not mid and first==expected_first else '?')
    recovered=''.join(got)
    good=missed==0 and excess==0 and recovered=='1001' and np.interp(3.9e-6,t,y)>1.65
    lows=[(rises[rises>f][0]-f)*1e6 for f in falls if (rises>f).any()]
    min_low=round(min(lows),3) if lows else ''
    return [id,phase,noise,thr,c,detune,jitter,alt,clip,ampl,width,int(invert),hyst,len(falls),len(rises),missed,excess,round(max(matched),1) if matched else '',round(max(release),1) if release else '',recovered,'LOLOS' if good else 'GAGAL',min_low]
RXS=[('RX01',{}),('RX02',{'phase':90}),('RX03',{'phase':180}),('RX04',{'phase':270}),('RX05',{'noise':.03}),('RX06',{'noise':.10}),('RX07',{'thr':.60}),('RX08',{'thr':1.0}),('RX09',{'c':22}),('RX10',{'c':47}),('RX11',{'c':1000}),('RX12',{'thr':4}),('RX13',{'invert':True}),('RX14',{'clip':.25}),('RX15',{'jitter':2.5}),('RX16',{'detune':1.2}),('RX17',{'ampl':.55}),('RX18',{'width':2.0}),('RX19',{'noise':.65})]+[('RX'+str(20+j),{'phase':j*90,'hyst':.08}) for j in range(4)]+[('RX24',{'alt':1.0})]+[('RX25',{'width':2.0}),('RX26',{'width':2.0,'ampl':.55}),('RX27',{'width':2.0,'noise':.10}),('RX28',{'width':2.0,'detune':1.2}),('RX29',{'width':2.0,'c':47}),('RX30',{'width':2.0,'hyst':0})]
def tx(id,mode):
    # Synthetic R2/R4 stimulus: Manchester half-bit gate and fc/16, reset at 7–8 us and from 20 us.
    cmd='u(time-4u)*u(4u+'+str(BIT/2)+'-time)+u(time-4u-'+str(BIT/2+BIT)+')'
    base=f"""Vsrc drive 0 sin(0 1 13.56meg)
{rfcore(CT)}
{detector(CENV_P)}
Barm arm 0 V=u(time-4u)
Bman man 0 V={cmd}
Bsub sub 0 V=u(sin(2*pi*847500*(time-4u)+0.01))
Breset reset 0 V=u(time-7u)*u(8u-time)+u(time-20u)
Bref req 0 V=v(arm)*v(man)*v(sub)"""
    expr={'nom':'v(req)*(1-v(reset))','inv':'(1-v(req))*(1-v(reset))','reset':'v(req)','open':'0'}[mode]
    base+=f"""
Bgate gate 0 V={expr}
Smod rf load gate 0 switchmod
.model switchmod SW(Ron=2 Roff=1e9 Vt=0.5 Vh=0)
Rload load 0 330"""
    t,req,rst,g,rf,load,il=simulate(id,base,['v(req)','v(reset)','v(gate)','v(rf)','v(load)','i(Lreader)'], 'tran 5n 23u 0 2n')
    ref=(req>.5)&(rst<.5); actual=g>.5
    ix=np.flatnonzero(ref!=actual); peak=np.max(np.abs(load))/330
    on_during_reset = (actual & (rst > .5)).astype(float)
    duration_s = np.sum(np.diff(t) * (on_during_reset[:-1] + on_during_reset[1:]) / 2)
    return [id,mode,round(t[ix[0]]*1e6,4) if len(ix) else '',round(duration_s*1e6,4),round(peak*1000,3),round(peak**2*330*1000,3),'GAGAL' if len(ix) else 'LOLOS']
if __name__=='__main__':
    rows=[rx(i,**p) for i,p in RXS]
    table('rx_sweep.csv','ID,Fase_deg,Noise_Vpk,Vref_V,Cenv_pF,Faktor_Ct,Offset_us,Jitter_alternatif_us,Klip_V,Drive_Vpk,Jeda_us,Inversi,Histeresis_setengah_V,Tepi_turun,Tepi_naik,Jeda_gagal,Tepi_ekstra,Delay_turun_maks_ns,Delay_naik_maks_ns,Bit_model,Status,Jeda_keluar_min_us'.split(','),rows)
    table('tx_sweep.csv',['ID','Mode','Beda_pertama_us','ON_saat_reset_us','Iload_puncak_mA','Pload_puncak_mW','Status'],[tx('TX0'+str(i),mode) for i,mode in enumerate(['nom','inv','reset','open'],1)])
    for id,factor in [('AC01',1),('AC02',1.2)]:
        simulate(id,'Vac drive 0 ac 1\n'+rfcore(CT*factor),['vm(rf)'],'ac lin 801 8meg 18meg')
