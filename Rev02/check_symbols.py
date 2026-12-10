"""Bandingkan tepi SPICE 10 frame dengan daftar slot manual di file terpisah."""
import csv
import numpy as np
from run_revision import HERE, OUT, spice, save
from rf_oracle import ETU
def results():
    with (HERE/'symbols_reference.csv').open() as f:
        for row in csv.DictReader(f):
            n=int(row['case'])
            template=(OUT/'decks'/f'FRAME{n}.cir').read_text()
            t,rf,env,sense,y=spice(f'symbol_oracle_{n}',template,f'FRAME{n}')
            level=y>1.65
            ix=np.flatnonzero(level[1:]!=level[:-1])+1
            ix=ix[t[ix]>3.5e-6]
            # Marker latihan berdiri satu ETU sebelum boundary data.
            mark=4+.23*n
            starts=[mark]+[mark+ETU*(1+int(h)/2) for h in row['half_slots_from_first_data_boundary'].split()]
            reference=sorted((s+delay,state) for s in starts for delay,state in [(0,False),(2.3,True)])
            assert len(reference)==len(ix),(n,len(ix))
            for j,(start,up) in zip(ix,reference):
                observed=t[j]*1e6
                assert up==level[j] and -.05<=observed-start<=1.8,(n,j)
                yield [n,row['word'],start,'rise' if up else 'fall',observed,observed-start,'PASS']
if __name__=='__main__':
    save('symbol_edges.csv','case,word,expected_boundary_us,edge,observed_us,delay_us,status',results())
