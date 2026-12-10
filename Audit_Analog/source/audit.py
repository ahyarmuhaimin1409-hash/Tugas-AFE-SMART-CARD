"""Numerical cross-checks and golden pin traces (MODEL only)."""
from run import *
def audit():
    a=np.loadtxt(OUT/'RX01.dat').T
    b=np.loadtxt(OUT/'RX_xschem.dat').T
    aligned=np.interp(a[0],b[0],b[2])
    deck=(SRC/'RX01.cir').read_text().replace('43u 0 2n','43u 0 1n').replace('RX01.dat','STEP.dat')
    (SRC/'STEP.cir').write_text(deck)
    rr=subprocess.run([sys.executable,str(SRC/'engine.py'),str(SRC/'STEP.cir')],cwd=OUT,capture_output=True,text=True,check=True)
    (OUT/'STEP.log').write_text(rr.stdout)
    fine=np.loadtxt(OUT/'STEP.dat').T
    def delays(d):
        f=d[0][1:][(d[-1][:-1]>1.65)&(d[-1][1:]<1.65)]
        return f[f>3.5e-6]-GOLD
    err=max(abs(delays(a)-delays(fine)))*1e9
    table('audit.csv',['Periksa','Nilai','Unit'],[['ENV deck modular vs nominal, maks',max(abs(a[2]-aligned)),'V'],['Perubahan waktu tepi turun maks, 2 ns vs 1 ns',err,'ns']])
    for id,col,sig in [('RX01',4,'rx_data'),('TX01',3,'tx_gate')]:
        d=np.loadtxt(OUT/(id+'.dat')).T; bits=d[col]>(1.65 if id.startswith('RX') else .5)
        with (OUT/(id+'.vcd')).open('w') as f:
            f.write('$timescale 1 ps $end\n$scope module afe_model $end\n$var wire 1 ! '+sig+' $end\n$upscope $end\n$enddefinitions $end\n')
            for ix in np.r_[0,np.flatnonzero(bits[1:]!=bits[:-1])+1]:
                f.write(f'#{round(d[0][ix]*1e12)}\n{int(bits[ix])}!\n')
if __name__=='__main__': audit()
