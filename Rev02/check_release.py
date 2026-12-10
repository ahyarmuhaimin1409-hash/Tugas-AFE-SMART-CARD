"""Verifikasi konsistensi CSV dan kontrol setelah clean run."""
import csv
from pathlib import Path
root=Path(__file__).resolve().parent/'hasil'
def read(file):
    with (root/file).open() as f:return list(csv.DictReader(f))
def check(test,label):
    if not test:raise ValueError(label)
    print('PASS',label)
rx=read('rx_sweep.csv')
check(len(set(r['ID'] for r in rx))==64,'64 kombinasi RX unik')
check(sum(r['edge_verdict']=='PASS' for r in rx)==56,'56 lolos kontrak tepi')
for phase in ('0','180'):
    pair={r['Cenv_pF']:r['edge_verdict'] for r in rx if r['phase_deg']==phase and r['noise_Vpk']=='0' and r['drive_Vpk']=='1' and r['Ct_ratio']=='1'}
    check(pair['100']!='PASS' and pair['47']=='PASS','regresi Cenv pada fase '+phase)
frames=read('frames.csv')
check(len({r['expected'] for r in frames})==10 and all(r['verdict']=='PASS' for r in frames),'10 pola dengan akuisisi marker')
ac=read('matching.csv')
check(len(ac)==36 and all(abs(float(r['python_MHz'])-float(r['spice_MHz']))<=.0125001 for r in ac),'36 puncak AC pada batas satu bin')
load=read('load.csv')
check(len(load)==18 and all(abs(float(r['Pavg_mW'])-float(r['Irms_mA'])**2*float(r['Rload_ohm'])/1000)<.001 for r in load),'18 identitas daya')
timing=read('tx_afe_timing.csv')
check(len(timing)==8 and all((r['verdict']=='PASS')==(r['mode'] in ['nominal','reset_hold']) for r in timing),'FDT dua target, empat mode')
for r in timing:
    # Pembanding manual dari tabel FDT asli yang diserahkan.
    nominal={'1172':86.4306784661,'1236':91.1504424779}[r['cycles']]
    check(abs(float(r['target_us'])-float(r['local_eof_us'])-nominal)<.000001,'target acuan '+r['cycles']+' '+r['mode'])
fault=read('rf_fault_log.csv')
check(len(fault)==24 and all((r['verdict']=='FAIL')==(r['stage']=='injected') for r in fault),'8 rangkaian PASS-FAIL-PASS')
check(len(read('mutations.csv'))==6 and all(r['test']=='PASS' for r in read('mutations.csv')),'kontrol dan mutasi checker')
