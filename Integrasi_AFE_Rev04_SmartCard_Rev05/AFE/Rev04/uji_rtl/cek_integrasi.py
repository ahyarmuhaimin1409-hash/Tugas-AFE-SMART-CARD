"""Run nominal 3-frame co-simulation and measure model timing on a common time axis."""
import csv, sys, subprocess
from pathlib import Path
import numpy as np
from afe_ke_rtl import HERE, WORK, afe, frame_bits, sequences, pause_starts
ROOT=HERE.parents[2]
OUT=ROOT/'bukti'
OUT.mkdir(exist_ok=True)
def spice(deck, name):
    p=WORK/(name+'.cir')
    p.write_text(deck)
    out=WORK/(name+'.dat')
    out.unlink(missing_ok=True)
    subprocess.run([sys.executable,str(afe.SRC/'engine.py'),str(p)], cwd=WORK,check=True,stdout=subprocess.DEVNULL)
    return np.loadtxt(out).T
def check_tx():
    tx=(afe.SRC/'TX01.cir').read_text()
    xt=(afe.SRC/'XT01.cir').read_text()
    sch=(afe.SRC.parent/'xschem/tag_tx.sch').read_text()
    assert xt[xt.index('.subckt FIELD'):xt.index('.control')].strip() in sch
    for s in (tx,xt,sch):
        assert 'Rdis env 0 4.7k' in s and 'Cenv env 0 33p' in s
    a=spice(tx.replace('TX01.dat','flat.dat'),'flat')
    b=spice(xt.replace('TX_xschem.dat','modular.dat'),'modular')
    # Compare the gate state away from the discontinuities, and RF/load voltages.
    t=np.arange(0.2e-6,22.9e-6,2e-9)
    metrics=[]
    for ia,ib in [(3,1),(4,2),(5,3)]:
        x=np.interp(t,a[0],a[ia]); y=np.interp(t,b[0],b[ib])
        metrics.append(float(np.sqrt(np.mean((x-y)**2))))
    if max(metrics)>0.05: raise ValueError(metrics)
    print("XT01 vs TX01 RMS (gate, RF, load), volts:",metrics)
def run():
    cal='--kalibrasi' in sys.argv
    lab='_kalibrasi' if cal else ''
    check_tx()
    cases=[('REQA',0,1172),('SEL',550_000_000,1172),('SELECT9',1_400_000_000,1236)]
    joined=WORK/'three.edges'
    with joined.open('w') as f:
        for k,offset,_ in cases:
            for ps,level in np.loadtxt(WORK/f'Rev04_baru_nominal_{k}.edges',dtype=int):
                f.write(f'{ps+offset} {level}\n')
    trace=WORK/'three.trace'
    r=subprocess.run([str(ROOT/'FPGA'/('obj_cal' if cal else 'obj_dir')/'Vtb_demo'),'+ALL',f'+EDGES={joined}',f'+TRACE={trace}'],check=True,capture_output=True,text=True)
    (OUT/('select_soc_fsm'+lab+'.log')).write_text(r.stdout)
    print(r.stdout)
    tr=np.loadtxt(trace)
    rows=[]
    tx=(afe.SRC/'TX01.cir').read_text()
    load=tx[tx.index('Smod rf'):tx.index('.control')]
    for idx,(kind,offset,target) in enumerate(cases):
        gate=tr[(tr[:,0]>offset)&(tr[:,0]<(cases[idx+1][1] if idx<2 else np.inf))&(tr[:,1]==1)&(tr[:,2]==1),0]
        tg=(gate[0]-offset)*1e-12
        end=pause_starts(sequences(frame_bits(kind)[0],True))[-1]+2.3e-6
        edges=np.loadtxt(WORK/f'Rev04_baru_nominal_{kind}.edges')
        rise=edges[edges[:,1]==1][-1,0]*1e-12
        # Same absolute local timeline as the PCD drive; replay only first ON pulse.
        # Reference network shares ideal RF source but its switch stays open.
        src=(WORK/f'Rev04_baru_nominal_{kind}.cir').read_text().split('.control')[0]
        network=afe.rfcore(afe.CT)+'\n'+afe.detector(33)+'\n'+load
        # Duplicate as subcircuits for a directly comparable unmodulated reader current.
        deck=src.split('Rdriver')[0]+'.subckt coupled drive gate\n'+network+'\n.ends coupled\n'
        deck+=f'Xactive drive gate coupled\nXref drive 0 coupled\nVgate gate 0 PWL(0 0 {tg-1e-10:.14g} 0 {tg:.14g} 1 {tg+0.4e-6:.14g} 1)\n'
        name='fdt_'+kind
        deck+=f'.control\nset wr_singlescale\nset numdgt=12\ntran 1n {tg+0.4e-6:.14g} {end-0.1e-6:.14g} 2n\nwrdata {name}.dat i(l.xactive.lreader) i(l.xref.lreader)\n.endc\n.end\n'
        t,im,ref=spice(deck,name)
        diff=np.abs(im-ref)
        # Engineering marker, NOT the ISO analog waveform test procedure.
        pk=max(diff[t>=tg])
        if pk<1e-4 or max(diff[t<tg-1e-9])>0.01*pk: raise RuntimeError('invalid current reference')
        marker=t[np.flatnonzero((t>=tg)&(diff>=0.1*pk))[0]]
        rows.append([kind,target,*[round(v*1e6,6) for v in (end,rise,tg,marker,marker-end)],round((marker-end)/afe.T,3),round((marker-end)/afe.T-target,3)])
    with (OUT/('fdt_model'+lab+'.csv')).open('w',newline='') as f:
        w=csv.writer(f);w.writerow(['frame','target_Fc','akhir_jeda_drive_us','RX_DATA_naik_us','gate_ON_us','delta_Ireader_10pct_us','FDT_proxy_us','FDT_proxy_Fc','selisih_Fc']);w.writerows(rows)
    print(rows)
    if cal and any(abs(r[-1])>1.5 for r in rows): raise ValueError("Regresi waktu model nominal melebihi 1,5 Fc")
if __name__=='__main__':run()
