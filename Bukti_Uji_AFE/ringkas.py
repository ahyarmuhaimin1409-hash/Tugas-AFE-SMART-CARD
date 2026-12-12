"""Hitung hasil decoder per rancangan dan versi RTL dari tabel audit."""
import csv, sys
from collections import Counter
count=Counter()
passed=Counter()
seen=set()
with open(sys.argv[1] if len(sys.argv)>1 else 'ab.csv',newline='') as f:
    for row in csv.DictReader(f):
        key=(row['design'],row['rtl'])
        trial=key+(row['case'],row['frame'],row['phase'])
        if trial in seen: raise ValueError(f"Duplikat {trial}")
        seen.add(trial)
        if row['passed'] not in ('0','1'): raise ValueError(trial)
        count[key]+=1
        passed[key]+=int(row['passed'])
for key in sorted(count):
    print(*key, f"{passed[key]}/{count[key]} memenuhi kriteria")
for design,n in [('Rev04',30),('Rev06',6)]:
    for version in ['tim','integrasi']:
        if count[design,version]!=n: raise ValueError(f"Tabel tidak lengkap {design} {version}")
