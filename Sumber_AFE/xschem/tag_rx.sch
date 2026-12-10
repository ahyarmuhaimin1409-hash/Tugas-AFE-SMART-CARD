v {xschem version=3.4.5 file_version=1.2}
G {}
K {}
V {}
S {}
E {}
N 160 100 220 100 {lab=rf}
N 280 100 320 100 {lab=env}
N 320 100 400 100 {lab=env}
N 400 100 480 100 {lab=env}
N 320 100 320 130 {lab=env}
N 400 100 400 130 {lab=env}
N 320 190 320 210 {lab=0}
N 400 190 400 210 {lab=0}
N 560 100 620 100 {lab=rx}
C {Xfield.sym} 100 100 0 0 {name=Xrf}
C {D.sym} 250 100 0 0 {name=Denv}
C {R.sym} 320 160 0 0 {name=Rdis value=10k}
C {C.sym} 400 160 0 0 {name=Cenv value=47p}
C {Xcmp.sym} 520 100 0 0 {name=Xcmp}
C {devices/lab_wire.sym} 200 100 0 0 {name=p1 lab=rf}
C {devices/lab_wire.sym} 450 100 0 0 {name=p2 lab=env}
C {devices/lab_pin.sym} 620 100 0 1 {name=p3 lab=rx}
C {devices/gnd.sym} 320 210 0 0 {name=g1 lab=0}
C {devices/gnd.sym} 400 210 0 0 {name=g2 lab=0}
T {PICC | detektor RX nominal (RX01)} 40 0 0 0 .45 .45 {}
C {devices/code_shown.sym} 40 270 0 0 {name=MODELS only_toplevel=true value=".subckt FIELD rf
Bdrive drive 0 V=1*(1-((u(time-8.7197640118e-06)-u(time-1.10197640118e-05))+(u(time-2.28790560472e-05)-u(time-2.51790560472e-05))+(u(time-3.70383480826e-05)-u(time-3.93383480826e-05))))*sin(2*pi*13.56meg*time+0*pi/180)
Rdriver drive primary 25
Creader primary pr 1.37759286328e-10
Rreader pr pcoil 1
Lreader pcoil 0 1u
Ltag tcoil 0 1.5u
Klink Lreader Ltag 0.12
Rtag tcoil rf 5
Ctune rf 0 9.18395242188e-11
Rloss rf 0 10k
.ends FIELD
.model Dsch D(Is=2u N=1.06 Rs=3 Cjo=2p)
.subckt CMP env rx
Bsense sense 0 V=min(v(env),9)+0*sin(2*pi*2meg*time)
Brx rx 0 V=3.3*u(1*(v(sense)-0.4))
.ends CMP
.control
tran 5n 43u 0 2n
set wr_singlescale
set numdgt=10
wrdata RX_xschem.dat v(rf) v(env) v(rx)
.endc"}
