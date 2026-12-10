from pathlib import Path
import sys
root=Path(__file__).resolve().parents[1]; sys.path.insert(0,str(root/'source'))
from run import *
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.patches import Polygon,Rectangle
figdir=root/'figures'; figdir.mkdir(exist_ok=True)
plt.rcParams.update({'font.size':10,'axes.spines.top':False,'axes.spines.right':False,'axes.grid':True,'grid.alpha':.19,'figure.dpi':145})
navy='#173554';teal='#007f7a';orange='#c55b20'
def data(i):return np.loadtxt(OUT/(i+'.dat')).T
def save(name):
 plt.tight_layout();plt.savefig(figdir/(name+'.png'),bbox_inches='tight');plt.close()
def panels(n):
 return plt.subplots(n,1,figsize=(8,1.35*n+.5),sharex=True)
def plotset(ax,id,labels,ix,window):
 d=data(id); t=d[0]*1e6; m=(t>=window[0])&(t<=window[1])
 for a,j,label in zip(ax,ix,labels):
    a.plot(t[m],d[j][m],lw=.85,color=teal);a.set_ylabel(label)
 ax[-1].set_xlabel('Waktu (µs)')
f,ax=panels(3);plotset(ax,'RX01',['RF tag (V)','ENV (V)','RX (V)'],[1,2,4],(7.8,12));ax[1].axhline(.4,color=orange,ls='--',label='Vref = 0,4 V');ax[1].legend(loc='upper right',fontsize=8);save('rx')
f,ax=panels(2)
for id,color in [('RX01',teal),('RX11',orange)]:
 t,r,e,s,y=data(id);m=(t>8e-6)&(t<12e-6);ax[0].plot(t[m]*1e6,e[m],label=id,color=color);ax[1].plot(t[m]*1e6,y[m],label=id,color=color)
ax[0].legend(ncol=2);ax[0].set_ylabel('ENV (V)');ax[1].set_ylabel('RX (V)');ax[1].set_xlabel('Waktu (µs)');ax[0].axhline(.4,ls='--',color=navy);save('fault')
f,ax=panels(2)
for id,color in [('RX03',orange),('RX22',teal)]:
 t,rf,e,s,y=data(id);m=(t>9.65e-6)&(t<10.04e-6);ax[0].plot(t[m]*1e6,e[m],color=color,label=id);ax[1].plot(t[m]*1e6,y[m],color=color,label=id)
ax[0].set_ylabel('ENV (V)');ax[1].set_ylabel('RX (V)');ax[0].axhline(.4,color=navy,ls='--');ax[1].legend(ncol=2);ax[1].set_xlabel('Waktu (µs)');save('phase')
f,a=plt.subplots(figsize=(8,2.7))
arows=[]
for id,color,fac in [('AC01',teal,1),('AC02',orange,1.2)]:
 freq,v=data(id);peak=np.argmax(v);sel=freq[v>=max(v)/np.sqrt(2)]; bw=sel[-1]-sel[0]
 a.plot(freq/1e6,v,label=f'{id} · Ct × {fac}',color=color)
 arows.append([id,CT*fac*1e12,freq[peak]/1e6,max(v),sel[0]/1e6,sel[-1]/1e6,freq[peak]/bw])
a.axvline(13.56,color=navy,ls='--',lw=.9);a.legend();a.set(xlabel='Frekuensi (MHz)',ylabel='|Vtag / Vdrive|');save('ac')
table('ac_metrics.csv',['ID','Ct_pF','Peak_MHz','Gain_peak','F_low_MHz','F_high_MHz','Q_loaded'],arows)
f,ax=panels(3)
def rms(id):
 t,req,rst,g,rf,load,il=data(id)
 grid=np.arange(4e-6,19.9e-6,T)
 samples=grid[:,None]+np.arange(100)*T/100
 return grid,np.sqrt(np.mean(np.interp(samples,t,il)**2,axis=1))*1e3
t,req,rst,g,rf,load,il=data('TX01');m=(t>=3.7e-6)&(t<11e-6)
ax[0].plot(t[m]*1e6,g[m],label='Gate',color=teal);ax[0].plot(t[m]*1e6,rst[m],ls='--',label='Reset',color=orange);ax[0].legend(ncol=2,fontsize=8);ax[0].set_ylabel('Logika (0/1)')
ax[1].plot(t[m]*1e6,load[m]/330*1e3,color=teal,lw=.75);ax[1].set_ylabel('Iload (mA)')
grid,rs=rms('TX01');_,ro=rms('TX04')
for vals,id,co in [(rs,'TX01',teal),(ro,'TX04',orange)]:
 mm=grid<11e-6;ax[2].plot(grid[mm]*1e6,vals[mm],color=co,label=id)
ax[2].legend(ncol=2,fontsize=8);ax[2].set(ylabel='Ireader RMS\n(mA/siklus)',xlabel='Waktu (µs)');save('tx')
table('reader.csv',['Waktu_us','Ireader_nom_mArms','Ireader_open_mArms','Delta_mA'],zip(grid*1e6,rs,ro,rs-ro))
# Electrical drawing of receiver and switched branch; source network specified in report.
f,a=plt.subplots(figsize=(9,4.0));a.axis('off');a.set_xlim(-.1,10.2);a.set_ylim(-.2,4)
def line(x,y,X,Y):a.plot([x,X],[y,Y],color=navy,lw=1.6)
def label(x,y,s,**kw):a.text(x,y,s,color=navy,fontsize=9,**kw)
def node(x,y):a.plot(x,y,'o',color=teal,ms=4)
def box(x,y,w,h,s):
 a.add_patch(Rectangle((x,y),w,h,fc='#eef5f4',ec=navy));label(x+w/2,y+h/2,s,ha='center',va='center')
def gnd(x,y):
 for i in range(3):line(x-.18+.05*i,y-.06*i,x+.18-.05*i,y-.06*i)
box(.0,2.18,1.7,.74,'Reader + antena\nberkopel (A1)');line(1.7,2.55,3.2,2.55);label(1.84,2.75,'RF_IN');node(2.2,2.55)
a.add_patch(Polygon([[3.2,2.32],[3.2,2.78],[3.62,2.55]],fc='white',ec=navy));line(3.62,2.3,3.62,2.8);label(3.15,2.98,'Denv');line(3.62,2.55,6.8,2.55);label(4.12,2.82,'ENV');node(4.3,2.55);node(5.4,2.55)
line(4.3,2.55,4.3,1.75);box(4.16,1.12,.28,.63,'');label(3.15,1.38,'10 kΩ');line(4.3,1.12,4.3,.7);gnd(4.3,.7)
line(5.4,2.55,5.4,1.65);line(5.13,1.65,5.67,1.65);line(5.13,1.53,5.67,1.53);line(5.4,1.53,5.4,.7);gnd(5.4,.7);label(5.67,1.45,'33 pF')
a.add_patch(Polygon([[6.8,1.65],[6.8,2.92],[8.25,2.29]],fc='#eef5f4',ec=navy));label(6.92,2.47,'+');label(6.92,1.98,'−');line(6.45,1.98,6.8,1.98);label(6.14,1.65,'0,8±0,2 V');line(8.25,2.29,9.7,2.29);label(8.4,2.55,'RX_DATA')
line(2.2,2.55,2.2,1.95);box(1.6,1.4,1.2,.55,'Smod');line(2.2,1.4,2.2,1.16);box(2.07,.6,.26,.56,'');label(2.5,.8,'330 Ω');line(2.2,.6,2.2,.32);gnd(2.2,.32);line(.65,1.68,1.6,1.68);label(.3,1.88,'TX_MOD')
save('circuit')
f,a=plt.subplots(figsize=(9,2.8));a.axis('off');lines=(SRC/'RX22.cir').read_text().splitlines();block='\n'.join(lines[11:20]);a.text(.02,.95,block,va='top',fontfamily='monospace',fontsize=10,color=navy);save('code')
