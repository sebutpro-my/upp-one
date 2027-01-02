# UPP ONE V1.4 — Peruntukan & Kewangan (Fasa 6A)

Merekod dan memantau sahaja; bayaran sebenar dibuat melalui sistem kewangan rasmi.

- **Peruntukan:** asal, tambahan, pengurangan dan pindahan bagi vot P73 (73001–73010) atau
  sumber lain. Lejar tidak boleh dipinda; kesilapan dibetulkan dengan rekod baharu.
- **Projek:** pecahan vot, unjuran tahunan, APK, nilai kontrak semasa dan baki.
- **Tuntutan:** diterima, semakan, perakuan PIC, dokumen lengkap, dikemukakan, selesai; kuiri.
- **Bayaran:** baucar, wang tahanan, LAD dan potongan. Boleh dibatalkan dengan sebab.

## Siapa
| Tindakan | Peranan |
|---|---|
| Peruntukan, tuntutan, semakan, bayaran | Pembantu Kewangan (`finance.create`) |
| Perakuan, APK, unjuran | PIC projek |
| Pecahan vot | Pembantu Kewangan atau PIC |
| Lihat sahaja | Ketua Unit, Pengurusan, Pegawai Teknikal lain |

## Kiraan
- Komitmen bermula apabila tarikh SST dan harga kontrak diisi.
- Projek satu tahun atau tahun akhir: baki kontrak pada awal tahun. Projek yang mempunyai
  peruntukan atau unjuran tahun berikutnya: terhad kepada peruntukan tahun itu.
- Ditutup atau dibatalkan tanpa tuntutan terbuka: baki komitmen dilepaskan.
- Wang tahanan kekal dalam baki kontrak. LAD mengurangkan perbelanjaan.
- Kod projek yang sama dengan kod vot digunakan sebagai vot lalai.

## Pemasangan
1. Backup. 2. `20270103000100_finance_foundation.sql` (`MODUL KEWANGAN DIPASANG`).
3. Staging sahaja: ujian `F01-F12 PASS`. 4. Deploy dengan `enable_finance`.
Undur: deploy semula tanpa `enable_finance`.

## V1.4.1
- `20270104000100`: Pentadbiran aktif boleh menjadi PIC projek, tanpa kuasa kewangan.
- `20270105000100`: rekod peruntukan boleh dibatalkan dengan sebab (`V01-V04 PASS`).
  Jalankan SEBELUM deploy aplikasi.
- Jalur "LAMAN UJIAN" pada alamat staging; pintasan Kewangan, Unjuran dan APK dalam projek.

## V1.4.2 — Penjimatan projek
- `20270106000100` (`S01-S07 PASS`), selepas `20270105000100` dan SEBELUM deploy aplikasi.
- Penjimatan asal = siling − harga kontrak; baki = siling − nilai kontrak semasa + diterima − digunakan.
- Penjimatan boleh digunakan untuk projek lain hanya di bawah vot (atau sumber tanpa vot) yang sama,
  tidak melebihi baki vot itu. APK/VO melebihi baki dibenarkan dengan amaran.

## V1.4.3
- `20270107000100` (`Y01-Y03 PASS`): penjimatan P73, Pejabat Menteri Besar dan LKWA tidak boleh
  merentas tahun peruntukan. MAINJ, L171 dan L172 dikecualikan. Database sahaja.
