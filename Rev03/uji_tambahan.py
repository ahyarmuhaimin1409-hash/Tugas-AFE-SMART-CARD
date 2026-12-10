"""Jalankan dari folder mana pun dengan Python, numpy, dan libngspice."""
from pathlib import Path
import csv, sys
import numpy as np
HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE.parent/'Rev02'))
import run_revision as sim
from rf_oracle import decode_capture
def table(name, columns, rows):
    with (HERE/name).open('w',newline='') as f:
        w=csv.writer(f);w.writerow(columns.split(','));w.writerows(rows)
def receive():
    cases=[('baseline',47,10,.4,9,180),('slow',100,10,.4,9,180),('repair_RC',100,4.7,.4,9,180),('clip',47,10,.4,.25,180),('threshold',47,10,4,9,180),('phase0',47,10,.4,9,0)]
    output=[]
    for label,c,r,th,clip,ph in cases:
        deck=(HERE.parent/'Rev02/hasil/decks/FRAME2.cir').read_text().replace('0 47p',f'0 {c}p').replace('Rdis env 0 10k',f'Rdis env 0 {r}k').replace('Vt=0.4',f'Vt={th}').replace('v(env),9',f'v(env),{clip}').replace('13.56meg*time)',f'13.56meg*time+{ph}*pi/180)')
        t,rf,env,sense,y=sim.spice('RX_'+label,deck,'FRAME2')
        for clkphase in (0,5):
            grid=np.arange(3.5+clkphase*.001,t[-1]*1e6,.01)
            raw=y[np.searchsorted(t,grid*1e-6,'right')-1]>1.65
            sync=np.r_[raw[:2],raw[:-2]]
            bits,state=decode_capture(grid,sync,0,4)
            edges=np.flatnonzero(sync[1:]!=sync[:-1])+1
            # Tepi manual FRAME2: marker + tiga jeda pada pola 1001.
            starts=4.46+np.array([0,1.5,3,4.5])*128/13.56
            expected=np.sort(np.r_[starts,starts+2.3])
            failure=''
            for j,boundary in enumerate(expected):
                if len(edges)<=j:
                    failure=f'missing by {boundary+1.83:.4f} us';break
                observed=grid[edges[j]]
                if sync[edges[j]]!=bool(j%2) or not boundary-.05<=observed<=boundary+1.83:
                    failure=f'edge {j+1} at {observed:.4f} us';break
            if not failure and len(edges)>len(expected):failure='extra edge'
            passed=not failure and bits=='1001' and state=='valid'
            output.append([label,c,r,th,clip,ph,clkphase,bits,state,len(edges),failure,'PASS' if passed else 'FAIL'])
    return output
def transmit():
    rows=[]
    for label in ('nominal','bypass','protected'):
        deck=sim.deck('TX01')
        # Galat kontrol aktif antara 5 dan 6 µs, reset asli dipertahankan.
        gate='v(req)' if label=='bypass' else 'v(req)*(1-v(error))*(1-v(reset))'
        if label=='protected':gate='v(upstream)*(1-v(error))*(1-v(reset))'
        deck=deck.replace('Bgate gate 0 V=v(req)*(1-v(reset))','Berror error 0 V=u(time-5u)*u(6u-time)\nBup upstream 0 V=v(req)\nBgate gate 0 V='+gate)
        t,req,reset,g,rf,v,reader=sim.spice('TX_'+label,deck,'TX01')
        us=t*1e6;error=(us>5)&(us<6)
        inhibited=(reset>.5)|error
        stable=np.ones(len(us),bool)
        for edge in (5,6,7,8,20):stable &= abs(us-edge)>.00001
        mismatch=stable&((g>.5)!=((req>.5)&~inhibited))
        leak=stable&inhibited&(abs(v)/330>.001)
        bad=mismatch|leak
        rows.append([label,np.count_nonzero(mismatch),np.count_nonzero(leak),us[np.flatnonzero(bad)[0]] if bad.any() else '', 'FAIL' if bad.any() else 'PASS'])
    return rows
if __name__=='__main__':
    sim.OUT=HERE/'hasil'
    for sub in ('logs','decks'):(sim.OUT/sub).mkdir(parents=True,exist_ok=True)
    rx=receive();tx=transmit()
    table('rx_regresi.csv','kasus,Cenv_pF,Rdis_kohm,Vt_V,clip_V,fase_RF_deg,fase_clock_ns,bits,status_decoder,tepi_sync,penyimpangan_pertama,verdict',rx)
    table('tx_interlock.csv','kasus,sampel_gate_salah,sampel_arus_saat_inhibit,pertama_us,verdict',tx)
    for row in rx:print(*row)
    for row in tx:print(*row)
    assert [r[-1] for r in tx]==['PASS','FAIL','PASS']
    assert all((r[-1]=='PASS')==(r[0] in ('baseline','repair_RC','phase0')) for r in rx)
