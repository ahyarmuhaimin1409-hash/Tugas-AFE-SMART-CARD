from pathlib import Path
import numpy as np
from run_revision import OUT, SRC, save, spice, deck
from rf_oracle import GOLD, ETU, inspect_edges, decode_capture

def mutation():
    t=np.arange(0,43,.01)
    for name,drop,extra,delay,expected in [('control',False,False,0,True),('missing',True,False,0,False),('extra',False,True,0,False),('late',False,False,2.05,False),('inside',False,False,1.79,True),('outside',False,False,1.81,False)]:
        pin=np.ones(len(t),bool)
        for i,x in enumerate(GOLD):
            if drop and i==1: continue
            start=x+(delay if i==1 else 0)
            pin[(t>=start)&(t<start+2.3)]=False
        if extra: pin[(t>=16)&(t<16.1)]=False
        status,div=inspect_edges(t,pin)
        assert (status=='PASS')==expected,name
        yield [name,status,div,expected,'PASS']
def schedules():
    name='FRAME2'
    template=(OUT/'decks'/(name+'.cir')).read_text()
    t,rf,env,sense,y=spice('FDT_input',template,'FRAME2')
    grid=np.arange(3.5,t[-1]*1e6,.01)
    pin=y[np.searchsorted(t,grid*1e-6,'right')-1]>1.65
    sync=np.r_[pin[:2],pin[:-2]]
    bits,state=decode_capture(grid,sync,0,4)
    assert (bits,state)==('1001','valid')
    mark=grid[np.flatnonzero(sync[:-1]&~sync[1:])[0]+1]
    # EOF lokal: penerima menutup frame panjang tetap setelah empat simbol.
    eof=grid[np.searchsorted(grid,mark+5*ETU)]
    for cycles in (1172,1236):
        target=eof+cycles/13.56
        for mode,shift in [('nominal',0),('early',-.6),('late',.6),('reset_hold',0)]:
            # Scheduler diskret 100 MHz, countdown dari EOF yang diterima.
            ticks=int(np.ceil(cycles*100/13.56))+round(shift*100)
            permit=eof+ticks*.01
            template=deck('FD01')
            start=template.index('Bgate');end=template.index('Smod')
            logic=f'Bpermit en 0 V=u(time-{permit}u)\nBgate gate 0 V=v(en)*u(sin(2*pi*847500*(time-{permit}u)+.01))*{int(mode!="reset_hold")}\n'
            template=(template[:start]+logic+template[end:]).replace('tran 5n 96u',f'tran 5n {target+3:.6f}u').replace('v(gate) v(load)','v(en) v(gate) v(load)')
            t,en,g,v=spice(f'FDT_{cycles}_{mode}',template,'FD01')
            def first(mask):
                ix=np.flatnonzero(mask)
                return t[ix[0]]*1e6 if len(ix) else None
            enable=first(en>.5);gate=first(g>.5);load=first(abs(v)/330>.001)
            good=(gate is None and load is None) if mode=='reset_hold' else load is not None and abs(load-target)<.05
            assert good==(mode in ('nominal','reset_hold'))
            yield [cycles,mode,mark,eof,target,enable,gate,load,(load-target)*1000 if load else None,'PASS' if good else 'FAIL']
def txfault():
    for phase in (.01,3.15):
        for fault in ('inverted','reset_bypass','open_switch','halfcycle'):
            for stage in ('baseline','injected','repair'):
                template=deck('TX01').replace('+0.01',f'+{phase}')
                if stage=='injected':
                    if fault=='inverted': template=template.replace('V=v(req)*(1-v(reset))','V=(1-v(req))*(1-v(reset))')
                    if fault=='reset_bypass':template=template.replace('V=v(req)*(1-v(reset))','V=v(req)')
                    if fault=='open_switch':template=template.replace('Ron=2 ','Ron=1e9 ')
                    if fault=='halfcycle':template=template.replace('V=v(req)*(1-v(reset))','V=v(arm)*v(man)*(1-v(sub))*(1-v(reset))')
                t,req,rst,g,rf,v,reader=spice(f'T_{phase}_{fault}_{stage}',template,'TX01')
                us=t*1e6
                # Kontrak waktu dihitung ulang, tanpa memakai Bref pada netlist.
                arm=us>4
                man=(us<4+ETU/2)|(us>4+1.5*ETU)
                sub=np.sin(2*np.pi*.8475*(us-4)+phase)>0
                reset=((us>7)&(us<8))|(us>20)
                # Hindari titik diskontinuitas ideal (<0,01 ns).
                stable=np.ones(len(t),bool)
                for x in [4,4+ETU/2,4+1.5*ETU,7,8,20]:stable &= abs(us-x)>.00001
                stable &= abs(np.sin(2*np.pi*.8475*(us-4)+phase))>.00006
                want=arm&man&sub&~reset
                bad=stable&((g>.5)!=want)
                # Efek beban ketika tersedia tegangan RF yang memadai.
                bad |= stable & want & (abs(rf)>.5) & (abs(v)/330<.001)
                ix=np.flatnonzero(bad)
                assert bool(len(ix))==(stage=='injected'),(fault,stage,us[ix[:2]])
                yield [phase,fault,stage,us[ix[0]] if len(ix) else None,'FAIL' if len(ix) else 'PASS']
if __name__=='__main__':
    save('mutations.csv','mutation,oracle,first_us,expected_pass,test',mutation())
    save('tx_afe_timing.csv','cycles,mode,sync_marker_us,local_eof_us,target_us,permit_us,gate_us,load_1mA_us,error_ns,verdict',schedules())
    save('rf_fault_log.csv','phase_rad,fault,stage,first_divergence_us,verdict',txfault())
