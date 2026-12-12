# Transparansi bantuan AI

Permintaan yang diterima pada percakapan ini adalah “bantu saya memperbaikinya” merujuk audit desain analog. Rincian di bawah adalah catatan pekerjaan asisten pada satu permintaan. Tidak ada rekaman prediksi mandiri peserta yang disertakan. Tiga langkah teknis ini tidak boleh dicatat sebagai tiga prompt mandiri peserta.

| Langkah asisten | Pemeriksaan yang dilakukan | Hasil dan batas |
|---|---|---|
| Kandidat ambang adaptif | Menguji perubahan referensi dan umpan balik di ngspice. | Percobaan awal tanpa bias tambahan hanya memperoleh dua pulsa pada medan lemah. Penambahan bias R14 dan penyesuaian resistor menghasilkan tiga pulsa. Perlu validasi board. |
| Perbedaan decoder | Memutar tepi yang sama ke dua versi R1 dan memeriksa EOF, data dan paritas. | Versi paket dipilih berdasarkan 30 pengujian. Reviewer R1 belum memberi keputusan. |
| Waktu balasan | Menguji ADV 0 serta 5 dan mengamati arus beban terpisah dari gate. | Kompensasi mengurangi selisih, masih ada keterlambatan. Nilai papan dipertahankan nol. |

Untuk sesi mentor, simpan prediksi asli sebelum membuka bantuan. Catat setiap penggunaan AI nyata secara terpisah dengan waktu, prediksi, prompt, klaim, uji mandiri, tautan bukti dan keputusan menerima, mengoreksi atau menolak. Jika tidak ditemukan kesalahan, catat pengujian yang memang dapat membantah klaim tersebut. Jangan membuat bukti retrospektif.
