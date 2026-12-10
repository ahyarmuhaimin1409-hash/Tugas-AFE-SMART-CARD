import numpy as np
from run_revision import OUT, spice, save
from rf_oracle import ETU,decode_capture
def trace():
    t,rf,env,sense,y=spice('symbol_trace',(OUT/'decks/FRAME2.cir').read_text(),'FRAME2')
    grid=np.arange(3.5,t[-1]*1e6,.01)
    idx=np.searchsorted(t,grid*1e-6,'right')-1
    raw=y[idx]>1.65
    sync=np.r_[raw[:2],raw[:-2]]
    anchor=grid[np.flatnonzero(sync[:-1]&~sync[1:])[0]+1]
    symbol=['']*len(grid);valid=np.zeros(len(grid),int);error=valid.copy()
    for i in range(4):
        j=np.searchsorted(grid,anchor+(1+i+.5)*ETU+.55)
        bits,status=decode_capture(grid[:j+1],sync[:j+1],0,i+1)
        symbol[j]=bits[-1:] if status=='valid' else '?'
        valid[j]=int(status=='valid');error[j]=1-valid[j]
    save('rx_symbol_trace.csv','us,rf_V,env_V,raw,sync2,symbol,valid,error',zip(grid,rf[idx],env[idx],raw.astype(int),sync.astype(int),symbol,valid,error))
if __name__=='__main__':trace()
