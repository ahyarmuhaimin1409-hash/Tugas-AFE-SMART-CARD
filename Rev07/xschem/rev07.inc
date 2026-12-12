* All voltages relative to 0. Run ngspice -b afe07.cir in sim/.
* Model parameters for sweeps. Real hardware must be measured.
.param a=1 kk=0.12 ct=87.6p stray=1p ce=33p rd=4700 vcc=3.3 gap=2u
.param v_os=0 td1=5n cic=6p scalej=1 cgate=12.5p ronfit=0.12
.param enable=1 rtop=47k rbot=10k rfeed=470k fc=13.56meg fsub=847500
* Reader fixture inherited from Rev05. Three ASK pauses; no protocol frame.
Bmask mask 0 V=1-(u(time-6u)-u(time-6u-gap))-(u(time-15u)-u(time-15u-gap))-(u(time-24u)-u(time-24u-gap))
Bdrive drive 0 V=a*v(mask)*sin(2*pi*fc*time)
Rdrv drive pri 25
Creader pri pr 137.759286328p
Rreader pr pcoil 1
Lreader pcoil 0 1u
Klink Lreader L1 {kk}
* Card. Rloss is an equivalent parallel loss as in Rev05.
Cstray rf 0 {stray}
Vdd vdd 0 {vcc}
* Detector, attenuation, clamp, hysteresis and reference.
Cin vp 0 {cic}
* Arty JA 200 ohm onboard, lumped stub and pin estimates, links closed.
Cja ja4 0 7p
Rarty4 ja4 pad4 200
Cpad pad4 0 8p
Rarty2 pad2 ja2 200
Rarty3 pad3 ja3 200
Cen ja2 0 8p
Cmod ja3 0 8p
* Independent TX bench. Half-cycle subcarrier, window interrupted by EN.
Vmod pad3 0 pulse(0 {vcc} 31u 3n 3n {0.5/fsub-3n} {1/fsub})
Ven pad2 0 pwl(0 0 32u 0 32.005u {vcc*enable} 37u {vcc*enable} 37.005u 0 39u 0 39.005u {vcc*enable} 44u {vcc*enable} 44.005u 0)
* Positive half-wave load. D2 blocks direct forward body-diode conduction on negative RF.
.subckt mos06 drain gate g
MQ1 drain gate g g qfit W=1u L=1u
Cgs gate g {cgate}
Cgd gate drain 1.6p
Cds drain g 1.3p
Dbody g drain db
.ends mos06
* Surrogates, NOT vendor models. Q1 is DMN26D0UT (nominal fit).
.model qfit nmos(level=1 vto=0.8 kp={ronfit} lambda=0.01 rd=0.35 rs=0.35)
* Generic RF clamp, model assumption only. No device selected.
.model dz D(is=1n N=1.4 Rs=2 cjo=1p BV=5.1 IBV=1m)
.model db d(is=1n n=1.4 rs=1)
.model d70 d(is=8n n=1.08 rs=22 cjo={1.7p*scalej} vj=0.45 m=0.45 bv=70 ibv=10u)
.model d54 d(is=130n n=1.06 rs=3 cjo={10p*scalej} vj=0.45 m=0.45 bv=30 ibv=10u)
* U1 surrogate with delayed decision, push-pull and finite output resistance.
.subckt comp p m supply g out
* TLV3501 substitute, pin 6 tied to ground (enabled). Internal +/-3 mV.
Bdiff diff g V=v(p,m)-v_os
Sdecision supply dec diff g hcmp
.model hcmp SW(Ron=1 Roff=1e10 Vt=0 Vh=0.003)
Rdec dec g 100k
Eraw raw g dec g 1
Tlag raw g dl g z0=50 td={td1}
Rterm dl g 50
Ebuf drv g dl g 1
Rout drv out 30
.ends comp
.subckt and2 a b supply g out
Braw raw g V=v(supply,g)*(0.5+0.5*tanh((v(a,g)-0.5*v(supply,g))/0.35))*(0.5+0.5*tanh((v(b,g)-0.5*v(supply,g))/0.35))
Tlag raw g dl g z0=50 td=4n
Rterm dl g 50
Ebuf drv g dl g 1
Rout drv out 20
.ends and2
.options reltol=0.0003 method=gear maxord=2
.control
set wr_singlescale
set numdgt=9
tran 2n 46u 0 1n
wrdata wave.dat v(mask) v(rf) v(env) v(vp) v(ref) v(ja4) v(ja2) v(ja3) v(gate) v(drain) v(load) i(Lreader) v(y) v(pad4)
.endc
