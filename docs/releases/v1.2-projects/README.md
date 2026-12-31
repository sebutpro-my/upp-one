# UPP ONE V1.2 — Modul Projek & Kontrak (Fasa 5, versi pertama)

## Peraturan akses
| Tindakan | Siapa |
|---|---|
| Lihat semua projek | Semua peranan yang mempunyai `projects.view` |
| Daftar projek | Pegawai Teknikal, Pentadbiran |
| Kemas kini butiran, kontrak, kemajuan dan status | Pentadbiran (semua projek); Pegawai Teknikal (projek yang didaftar atau diselia) |
| Semak, luluskan atau kembalikan | Ketua Unit, Pengurusan |
| Tetapkan PIC | Ketua Unit |
| Tutup atau batalkan projek | Ketua Unit, Pengurusan |
| Kewangan | Lihat sahaja; semakan kewangan dibina bersama modul Kewangan |

- Sesiapa yang terakhir mengubah butiran tidak boleh meluluskannya sendiri.
- Kontrak, status dan kemajuan dibuka selepas kelulusan pertama.
- Pindaan butiran atau peruntukan memerlukan kelulusan semula; kerja tidak terhenti.
- "Siap" memerlukan kemajuan 100%. "Lewat jadual" mengikut tarikh EOT jika ada.

## Kenapa 154 kebenaran peranan tidak diubah
Aplikasi membandingkan jadual peranan Flutter dengan database semasa log masuk.
Jika salah satu diubah dahulu, pengguna peranan itu terkunci. Hak Pentadbiran
diberi dalam `private.project_can_create` dan `private.project_is_editor` sahaja.

## Belum termasuk
Import senarai sedia ada, lampiran dan gambar, lawatan tapak, APK/VO, LAD, bayaran,
aduan dan baik pulih, eksport, serta kad projek pada dashboard.

## Pemasangan
1. Backup production. 2. Staging: migration `20270101000100`, kemudian ujian
`P01-P13 PASS`. 3. CI branch `release/upp-one-v1.2-projects` hijau. 4. Production:
migration sahaja. 5. Merge dan deploy dengan `enable_projects` serta semua pilihan
sedia ada. Undur: deploy semula tanpa `enable_projects`.
