from pathlib import Path
import subprocess
root=Path('test5/FPGA').resolve()
edges=Path('ab/three6.edges').resolve()
with edges.open('w') as f:
 for kind,offset in [('REQA',0),('SEL',550000000),('SELECT9',1400000000)]:
  for line in Path(f'ab/nominal{kind}.edges').read_text().splitlines():
   stamp,bit=map(int,line.split())
   print(stamp+offset,bit,file=f)
r=subprocess.run([root/'obj_8051/Vtb_afe_8051','+EDGES='+str(edges)],cwd=root/'05_fpga/mem',check=True,capture_output=True,text=True)
Path('soc6.log').write_text(r.stdout+r.stderr)
print('\n'.join(x for x in r.stdout.splitlines() if '[PASS]' in x or '[FAIL]' in x or '===' in x))
assert 'ALL REAL OC8051 + FIRMWARE fw_picc_full.mem SOC-SIM TESTS PASSED' in r.stdout and '[FAIL]' not in r.stdout
