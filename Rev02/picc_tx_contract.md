# A3-D1 · Izin dan polaritas TX

Energi carrier berasal dari reader. PICC mengubah beban sekunder sehingga arus primer ikut berubah. Pada kontrak rilis, gate = enable AND manchester AND subcarrier AND NOT reset AND NOT error. Jika reset/error aktif atau enable rendah maka gate 0; jika manchester atau subcarrier rendah maka gate 0; kombinasi enable=manchester=subcarrier=1, reset=error=0 memberi gate 1. Idle=0. Subcarrier fc/16 = 847,5 kHz. Jalur SPICE lama hanya menyediakan reset; error terpisah masih merupakan persyaratan DUT tim.

Bukti: hasil/decks/T_0.01_reset_bypass_baseline.cir

Tindak lanjut: R2 memastikan default power-up dan error aktual.
