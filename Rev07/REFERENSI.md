# Referensi desain Rev06

- [Paket integrasi Rev05](https://github.com/ahyarmuhaimin1409-hash/Tugas-AFE-SMART-CARD/tree/main/Integrasi_AFE_Rev04_SmartCard_Rev05) dan [catatan pengujian fisik](https://github.com/ahyarmuhaimin1409-hash/Tugas-AFE-SMART-CARD/blob/main/Integrasi_AFE_Rev04_SmartCard_Rev05/CATATAN_BENCH.md). Acuan alokasi fungsi JA, parameter kumparan dan target jeda.
- [Digilent Arty A7-100 Master XDC](https://github.com/Digilent/digilent-xdc/blob/master/Arty-A7-100-Master.xdc), bagian Pmod Header JA untuk Rev D/E. [Skematik Arty A7 E.2](https://digilent.com/reference/_media/programmable-logic/arty-a7/arty-a7-e2-sch.pdf), lembar 1 untuk konektor JA dan resistor 200 Ω.
- [AMD DS181](https://docs.amd.com/v/u/en-US/ds181_Artix_7_Data_Sheet). Batas masukan, standar LVCMOS33, overshoot dan undershoot.
- [Texas Instruments TLV3501](https://www.ti.com/lit/ds/symlink/tlv3501.pdf), bagian 5–6 untuk pin DBV, histeresis dan batas masukan. [TI TLV3201](https://www.ti.com/lit/ds/symlink/tlv3201.pdf) hanya untuk pembanding awal.
- [TI SN74LVC1G08](https://www.ti.com/lit/ds/symlink/sn74lvc1g08.pdf). Tabel pin DBV dan rekomendasi operasi pada catu 3,3 V.
- [Diodes Incorporated DMN26D0UT](https://www.diodes.com/datasheet/download/DMN26D0UT.pdf). Halaman 1–2, orientasi SOT523 serta RDS(on) dan kapasitansi.
- [Nexperia BAS70](https://assets.nexperia.com/documents/data-sheet/BAS70.pdf) dan [BAT54S](https://assets.nexperia.com/documents/data-sheet/BAT54S.pdf). Perhatikan perbedaan penomoran varian tunggal dan pasangan seri.
- [Panduan Xschem](https://xschem.sourceforge.io/stefan/xschem_man/xschem_man.pdf). Label, simbol primitive serta netlist SPICE.

Nilai rangkaian baru dan kriteria uji merupakan usulan rekayasa untuk eksperimen. Periksa revisi datasheet, ketersediaan dan nomor kemasan sebelum memesan atau membuat PCB.
