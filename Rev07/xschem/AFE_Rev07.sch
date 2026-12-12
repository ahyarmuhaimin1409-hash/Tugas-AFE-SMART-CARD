v {xschem version=3.4.5 file_version=1.2}
G {}
K {}
V {}
S {}
E {}
T {AFE SMART CARD  /  REV07        13.56 MHz       |       PIN LABELS WITH THE SAME NAME ARE CONNECTED} 0 -80 0 0 0.48 0.48 {}
T {1    ANTENNA + DETECTOR} 0 -10 0 0 0.38 0.38 {}
T {2    SCHMITT RX  /  U1 pin 6 = 0} 480 -10 0 0 0.38 0.38 {}
T {3    TX LOGIC + HALF-WAVE LOAD} 960 -10 0 0 0.38 0.38 {}
T {4    3V3 DECOUPLING} 1440 -10 0 0 0.38 0.38 {}
C {L6h.sym} 115 110 0 0 {name=L1 value=1.5u}
C {devices/lab_pin.sym} 75 110 0 0 {name=p1 lab=tcoil}
C {devices/lab_pin.sym} 155 110 0 1 {name=p2 lab=0}
C {R6h.sym} 325 110 0 0 {name=Rcoil value=5}
C {devices/lab_pin.sym} 285 110 0 0 {name=p3 lab=tcoil}
C {devices/lab_pin.sym} 365 110 0 1 {name=p4 lab=rf}
C {C6h.sym} 115 220 0 0 {name=C1 value=87.6p}
C {devices/lab_pin.sym} 75 220 0 0 {name=p5 lab=rf}
C {devices/lab_pin.sym} 155 220 0 1 {name=p6 lab=0}
C {R6h.sym} 325 220 0 0 {name=Rloss value=10k}
C {devices/lab_pin.sym} 285 220 0 0 {name=p7 lab=rf}
C {devices/lab_pin.sym} 365 220 0 1 {name=p8 lab=0}
C {D6h.sym} 115 330 0 0 {name=D1 value=d70}
C {devices/lab_pin.sym} 75 330 0 0 {name=p9 lab=rf}
C {devices/lab_pin.sym} 155 330 0 1 {name=p10 lab=env}
C {R6h.sym} 325 330 0 0 {name=R1 value=4.7k}
C {devices/lab_pin.sym} 285 330 0 0 {name=p11 lab=env}
C {devices/lab_pin.sym} 365 330 0 1 {name=p12 lab=0}
C {C6h.sym} 115 440 0 0 {name=C2 value=33p}
C {devices/lab_pin.sym} 75 440 0 0 {name=p13 lab=env}
C {devices/lab_pin.sym} 155 440 0 1 {name=p14 lab=0}
C {R6h.sym} 325 440 0 0 {name=R2 value=10k}
C {devices/lab_pin.sym} 285 440 0 0 {name=p15 lab=env}
C {devices/lab_pin.sym} 365 440 0 1 {name=p16 lab=vp}
C {R6h.sym} 115 550 0 0 {name=R3 value=4.7k}
C {devices/lab_pin.sym} 75 550 0 0 {name=p17 lab=vp}
C {devices/lab_pin.sym} 155 550 0 1 {name=p18 lab=0}
C {D6h.sym} 325 550 0 0 {name=D3a value=d54}
C {devices/lab_pin.sym} 285 550 0 0 {name=p19 lab=0}
C {devices/lab_pin.sym} 365 550 0 1 {name=p20 lab=vp}
C {D6h.sym} 115 660 0 0 {name=D3b value=d54}
C {devices/lab_pin.sym} 75 660 0 0 {name=p21 lab=vp}
C {devices/lab_pin.sym} 155 660 0 1 {name=p22 lab=vdd}
C {R6h.sym} 590 110 0 0 {name=R4 value=470k}
C {devices/lab_pin.sym} 550 110 0 0 {name=p23 lab=rx}
C {devices/lab_pin.sym} 630 110 0 1 {name=p24 lab=vp}
C {R6h.sym} 805 110 0 0 {name=R5 value=47k}
C {devices/lab_pin.sym} 765 110 0 0 {name=p25 lab=env}
C {devices/lab_pin.sym} 845 110 0 1 {name=p26 lab=ref}
C {R6h.sym} 590 220 0 0 {name=R6 value=10k}
C {devices/lab_pin.sym} 550 220 0 0 {name=p27 lab=ref}
C {devices/lab_pin.sym} 630 220 0 1 {name=p28 lab=0}
C {C6h.sym} 805 220 0 0 {name=C3 value=1n}
C {devices/lab_pin.sym} 765 220 0 0 {name=p29 lab=ref}
C {devices/lab_pin.sym} 845 220 0 1 {name=p30 lab=0}
C {R6h.sym} 590 330 0 0 {name=R7 value=100}
C {devices/lab_pin.sym} 550 330 0 0 {name=p31 lab=rx}
C {devices/lab_pin.sym} 630 330 0 1 {name=p32 lab=ja4}
C {X6cmp.sym} 710 510 0 0 {name=XU1 value=comp}
C {devices/lab_pin.sym} 630 490 0 0 {name=p33 lab=vp}
C {devices/lab_pin.sym} 630 530 0 0 {name=p34 lab=ref}
C {devices/lab_pin.sym} 710 430 0 0 {name=p35 lab=vdd}
C {devices/lab_pin.sym} 710 590 0 1 {name=p36 lab=0}
C {devices/lab_pin.sym} 790 510 0 1 {name=p37 lab=rx}
C {R6h.sym} 1060 110 0 0 {name=R8 value=10k}
C {devices/lab_pin.sym} 1020 110 0 0 {name=p38 lab=ja2}
C {devices/lab_pin.sym} 1100 110 0 1 {name=p39 lab=0}
C {R6h.sym} 1275 110 0 0 {name=R9 value=10k}
C {devices/lab_pin.sym} 1235 110 0 0 {name=p40 lab=ja3}
C {devices/lab_pin.sym} 1315 110 0 1 {name=p41 lab=0}
C {R6h.sym} 1060 220 0 0 {name=R10 value=180}
C {devices/lab_pin.sym} 1020 220 0 0 {name=p42 lab=y}
C {devices/lab_pin.sym} 1100 220 0 1 {name=p43 lab=gate}
C {R6h.sym} 1275 220 0 0 {name=R11 value=47k}
C {devices/lab_pin.sym} 1235 220 0 0 {name=p44 lab=gate}
C {devices/lab_pin.sym} 1315 220 0 1 {name=p45 lab=0}
C {D6h.sym} 1060 330 0 0 {name=D2 value=d70}
C {devices/lab_pin.sym} 1020 330 0 0 {name=p46 lab=rf}
C {devices/lab_pin.sym} 1100 330 0 1 {name=p47 lab=load}
C {R6h.sym} 1275 330 0 0 {name=R12 value=330}
C {devices/lab_pin.sym} 1235 330 0 0 {name=p48 lab=load}
C {devices/lab_pin.sym} 1315 330 0 1 {name=p49 lab=drain}
C {R6h.sym} 1060 440 0 0 {name=R13 value=100k}
C {devices/lab_pin.sym} 1020 440 0 0 {name=p50 lab=drain}
C {devices/lab_pin.sym} 1100 440 0 1 {name=p51 lab=0}
C {X6and.sym} 1060 590 0 0 {name=XU2 value=and2}
C {devices/lab_pin.sym} 980 570 0 0 {name=p52 lab=ja2}
C {devices/lab_pin.sym} 980 610 0 0 {name=p53 lab=ja3}
C {devices/lab_pin.sym} 1060 510 0 0 {name=p54 lab=vdd}
C {devices/lab_pin.sym} 1060 670 0 1 {name=p55 lab=0}
C {devices/lab_pin.sym} 1140 590 0 1 {name=p56 lab=y}
C {X6fet.sym} 1300 590 0 0 {name=XQ1 value=mos06}
C {devices/lab_pin.sym} 1300 530 0 0 {name=p57 lab=drain}
C {devices/lab_pin.sym} 1240 590 0 0 {name=p58 lab=gate}
C {devices/lab_pin.sym} 1300 650 0 1 {name=p59 lab=0}
C {C6h.sym} 1560 110 0 0 {name=C5 value=100n}
C {devices/lab_pin.sym} 1520 110 0 0 {name=p60 lab=vdd}
C {devices/lab_pin.sym} 1600 110 0 1 {name=p61 lab=0}
C {C6h.sym} 1560 220 0 0 {name=C6 value=100n}
C {devices/lab_pin.sym} 1520 220 0 0 {name=p62 lab=vdd}
C {devices/lab_pin.sym} 1600 220 0 1 {name=p63 lab=0}
C {C6h.sym} 1560 330 0 0 {name=C7 value=1u}
C {devices/lab_pin.sym} 1520 330 0 0 {name=p64 lab=vdd}
C {devices/lab_pin.sym} 1600 330 0 1 {name=p65 lab=0}
T {D3a + D3b = BAT54S} 1450 420 0 0 0.25 0.25 {}
T {0 = GND   |   vdd = +3.3 V} 1450 462 0 0 0.25 0.25 {}
T {Q1 source and bulk = 0} 1450 504 0 0 0.25 0.25 {}
T {Rcoil, Rloss = model only} 1450 546 0 0 0.25 0.25 {}
T {C1 = 82p + 5.6p} 1450 588 0 0 0.25 0.25 {}
T {RF, ENV & VP MUST NOT GO TO PMOD.  JA2 = TX_EN   |   JA3 = TX_MOD   |   JA4 = RX_DATA.   BOARD RESISTORS AND TEST SOURCES IN rev07.inc} 0 735 0 0 0.33 0.33 {}
C {devices/code.sym} 1510 800 0 0 {name=TESTBENCH only_toplevel=true value=".include rev07.inc"}
C {D6h.sym} 320 660 0 0 {name=D4 value=dz}
C {devices/lab_pin.sym} 280 660 0 0 {name=p66 lab=rf}
C {devices/lab_pin.sym} 360 660 0 1 {name=p67 lab=mid}
C {D6h.sym} 590 660 0 0 {name=D5 value=dz}
C {devices/lab_pin.sym} 550 660 0 0 {name=p68 lab=0}
C {devices/lab_pin.sym} 630 660 0 1 {name=p69 lab=mid}
C {R6h.sym} 805 660 0 0 {name=R14 value=680k}
C {devices/lab_pin.sym} 765 660 0 0 {name=p70 lab=vdd}
C {devices/lab_pin.sym} 845 660 0 1 {name=p71 lab=ref}
