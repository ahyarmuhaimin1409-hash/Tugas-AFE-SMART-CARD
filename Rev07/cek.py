"""Checks saved evidence without a simulator. Deliberately independent of exit code from a single run."""
from pathlib import Path
import csv, itertools, math
root=Path(__file__).resolve().parent/'hasil'
def rows(name):
 with (root/(name+'.csv')).open() as f:return list(csv.DictReader(f))
def test(ok,label):
 if not ok:raise ValueError('FAIL '+label)
 print('OK   '+label)
s=rows('sweep')
test(len(set(r['kasus'] for r in s))==len(s)==24 and [r['kasus'] for r in s if r['status']!='OK']==['galat_C2'],'23/24 dan kontrol negatif 1 nF')
test(all(float(r['min08_us'])>=1.6 and r['turun']==r['naik']=='3' for r in s if r['status']=='OK'),'3 jeda dan minimum 1,6 us')
test((root/'cek_skematik.txt').read_text().strip().endswith('OK'),'pin skematik')
m=rows('matching')
test(len(m)==108 and all(abs(float(r['python_MHz'])-float(r['SPICE_MHz']))<=.012501 for r in m),'108 perbandingan AC')
test(len(rows('daya'))==18 and all(math.isclose(float(r['Pavg_mW']),float(r['Irms_mA'])**2*.33,rel_tol=1e-5) for r in rows('daya') if r['element']=='R12'),'daya dan RMS R12')
test(len(rows('ramp'))==2 and all(float(r['gate_max_V'])<.4 for r in rows('ramp')),'gate inhibit saat ramp')
r=rows('integrasi')
for version,ref in [('R1_lama','0'),('R1_Rev05','1')]:
 sub=[x for x in r if x['decoder']==version]
 test(len(sub)==30==len({(x['case'],x['frame'],x['phase_ns']) for x in sub}) and all(x['analog_ok']=='1' and x['decoder_ok']==ref for x in sub),version+' 30 observasi sesuai pembanding')
for k in ('0','5'):
 log=(root/('soc'+k+'.log')).read_text()
 test('SOC-SIM TESTS PASSED' in log and '[FAIL]' not in log and 'SOC-WARN' not in log,'8051 ADV='+k)
 d=rows('timing_soc'+k)
 test(len(d)==3 and all(x['logic_current_ok']=='1' and float(x['peak_mA'])>=1 and float(x['logic_load_ns'])>=0 for x in d),'beban Rev07 ADV='+k)
 print('     Selisih waktu beban dari target (siklus)',[round(float(x['load_minus_target_cycles']),3) for x in d])
q=rows('comparison')
for key,n in [('base',23),('repair',32)]:
 z=[r for r in q if r['ID'].startswith(key)]
 test(len(z)==32 and all(x['pattern']=='011010' for x in z) and sum(r['verdict']=='PASS' for r in z)==n,key+f' {n}/32 latihan 011010')
test(len(rows('mutations'))==4 and all(x['expected_result_seen']=='1' for x in rows('mutations')),'empat pemeriksaan oracle')
t=rows('timing_budget')
test(len(t)==32 and all(x['expected_result_seen']=='1' and ((x['DUT']=='FAIL')==(x['mode'] in ('early','late','bypass_high'))) for x in t),'FDT model 20 sah + 12 gangguan')
test(all(0<=float(x['err_ns'])<=10 for x in t if x['DUT']=='PASS'),'izin model 100 MHz')
test([r['verdict'] for r in rows('batas')]==['PASS','PASS','FAIL','PASS','FAIL','FAIL'],'batas sensitivitas')
print('Selesai. Penerimaan hardware, FDT SoC dan pengesahan individual tetap terbuka.')
