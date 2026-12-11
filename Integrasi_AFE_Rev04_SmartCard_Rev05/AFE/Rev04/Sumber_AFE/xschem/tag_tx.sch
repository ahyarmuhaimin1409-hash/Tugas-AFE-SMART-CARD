v {xschem version=3.4.5 file_version=1.2}
G {}
K {}
V {}
S {}
E {}
N 160 100 300 100 {lab=rf}
N 300 100 300 140 {lab=rf}
N 300 140 340 140 {lab=rf}
N 160 200 300 200 {lab=gate}
N 300 160 300 200 {lab=gate}
N 300 160 340 160 {lab=gate}
N 420 150 510 150 {lab=load}
C {Xfield.sym} 100 100 0 0 {name=Xrf}
C {Xctrl.sym} 100 200 0 0 {name=Xctrl}
C {Xload.sym} 380 150 0 0 {name=Xload}
C {devices/lab_wire.sym} 240 100 0 0 {name=p1 lab=rf}
C {devices/lab_wire.sym} 240 200 0 0 {name=p2 lab=gate}
C {devices/lab_pin.sym} 510 150 0 1 {name=p3 lab=load}
T {PICC | modulasi beban (TX01)} 40 0 0 0 .45 .45 {}
C {devices/code_shown.sym} 40 280 0 0 {name=MODELS only_toplevel=true value=".subckt FIELD rf
Vsrc drive 0 sin(0 1 13.56meg)
Rdriver drive primary 25
Creader primary pr 1.37759286328e-10
Rreader pr pcoil 1
Lreader pcoil 0 1u
Ltag tcoil 0 1.5u
Klink Lreader Ltag 0.12
Rtag tcoil rf 5
Ctune rf 0 9.18395242188e-11
Rloss rf 0 10k
Denv rf env Dsch
.model Dsch D(Is=2u N=1.06 Rs=3 Cjo=2p)
Rdis env 0 4.7k
Cenv env 0 33p
.ends FIELD
.subckt CTRL gate
Barm arm 0 V=u(time-4u)
Bman man 0 V=u(time-4u)*u(4u+4.71976401179941e-06-time)+u(time-4u-1.4159292035398232e-05)
Bsub sub 0 V=u(sin(2*pi*847500*(time-4u)+0.01))
Breset reset 0 V=u(time-7u)*u(8u-time)+u(time-20u)
Bref req 0 V=v(arm)*v(man)*v(sub)
Bgate gate 0 V=v(req)*(1-v(reset))
.ends CTRL
.subckt LOAD rf gate load
Smod rf load gate 0 switchmod
.model switchmod SW(Ron=2 Roff=1e9 Vt=0.5 Vh=0)
Rload load 0 330
.ends LOAD
.control
tran 5n 23u 0 2n
set wr_singlescale
set numdgt=10
wrdata TX_xschem.dat v(gate) v(rf) v(load)
.endc"}
