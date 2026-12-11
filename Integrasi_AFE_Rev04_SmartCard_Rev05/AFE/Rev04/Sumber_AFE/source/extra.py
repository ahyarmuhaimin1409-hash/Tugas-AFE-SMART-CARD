"""Check timing for a synthetic FDT source and audit netlist-level controls."""
from run import *
def run_extra():
    rows=[]
    for id,n in [('FD01',1172),('FD02',1236)]:
        target=n/FC
        lines=f"""Vsrc drive 0 sin(0 1 13.56meg)
{rfcore(CT)}
{detector(CENV_P)}
Bgate gate 0 V=u(time-{target})*u(sin(2*pi*847500*(time-{target})+.01))
Smod rf load gate 0 m
.model m SW(Ron=2 Roff=1e9 Vt=0.5 Vh=0)
Rload load 0 330"""
        t,g,load=simulate(id,lines,['v(gate)','v(load)'],'tran 5n 96u 0 2n')
        at=t[np.flatnonzero(g>.5)[0]]
        on=t[np.flatnonzero(abs(load)/330>1e-3)[0]]
        rows.append([id,n,target*1e6,at*1e6,on*1e6,(on-at)*1e9])
    table('fdt.csv',['ID','Cycles','Cible_us','Gate_us','Iload_1mA_us','Gate_ke_1mA_ns'],rows)
if __name__=='__main__': run_extra()
