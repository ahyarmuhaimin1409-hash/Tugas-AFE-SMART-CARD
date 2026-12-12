"""Independent of the stimulus builder. Times in us. No DUT data used to set windows."""
import numpy as np
# Table values in half slots. None represents no pause.
rule={'00':0,'01':1,'10':None,'11':1}
def reference(bits,prev,epoch):
 half=64e6/13560000
 slots=[0]
 for j,pair in enumerate(zip(prev+bits,bits),1):
  off=rule[''.join(pair)]
  if off!=None:slots.append(2*j+off)
 return [(epoch+k*half+duration,state) for k in slots for duration,state in [(0,0),(2.3,1)]]
def edges(t,q):
 idx=np.where(np.diff(q.astype(int))!=0)[0]+1
 return [(float(t[i]),int(q[i])) for i in idx if t[i]>=3.5]
def judge(expected,obs):
 missing=extra=0;delta=[[],[]];first=None
 # Match equal-polarity edge in window, one to one.
 used=set()
 for x,level in expected:
  candidates=[(j,y) for j,(y,l) in enumerate(obs) if j not in used and l==level and -.05-1e-9<=y-x<=1.8+1e-9]
  if not candidates:
   missing+=1;first=min(first or 1e9,x+1.8)
  else:
   j,y=candidates[0];used.add(j);delta[level].append((y-x)*1000)
 for j,(y,l) in enumerate(obs):
  if j not in used:
   extra+=1;first=min(first or 1e9,y)
 return missing,extra,first,[max(v) if v else '' for v in delta]
def decode(t,q,prev,count):
 # Only a synchronized stream, declared prior bit and length are visible.
 idx=np.where(q[:-1]&~q[1:])[0]+1
 if not len(idx):return 'NO_MARKER'
 start=t[idx[0]]
 result=''
 for i in range(count):
  a=start+(i+1)*128/13.56
  j=np.searchsorted(t,[a+.55,a+.55+64/13.56])
  if max(j)>=len(q):return 'INCOMPLETE'
  x,m=~q[j]
  if m and not x:b='1'
  elif not m and x==(prev=='0'):b='0'
  else:return result+'?'
  prev=b;result+=b
 return result
def deadline_ps(eof_ns,n):
 from fractions import Fraction
 return Fraction(eof_ns*1000)+Fraction(n*10**12,13560000)
