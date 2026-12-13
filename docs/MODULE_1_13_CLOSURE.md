# UPP ONE — Module 1.13 Closure

**Tarikh:** 13 Disember 2026  
**Status:** Selesai dalam skop pembangunan; commit dokumentasi menunggu pengesahan pemilik projek.

## Skop dan hasil

- 1.13A: Dashboard Pentadbir Sistem, ringkasan akaun, peranan, pemantauan keselamatan, keutamaan tindakan dan tindakan pantas. Statistik belum tersedia menggunakan —, bukan sifar.
- 1.13B: Integrasi Managed Session; keutamaan dashboard unit_head, system_admin, technical_officer, administration, operational_support, finance, kemudian paparan sementara. Tiada pemberian permission baharu.
- Pengurusan Kakitangan dan Profil Saya menggunakan fungsi sedia ada. Pengurusan peranan dan audit individu melalui Pengurusan Kakitangan, tertakluk kepada kawalan akses asal.
- 1.13C-1: Pengujian langsung dan regresi Test Staff dilaporkan lulus tanpa pertukaran peranan.

## Rekod fail

- Baharu: `lib/pages/system_admin_dashboard_page.dart`.
- Dikemas kini: `lib/pages/managed_session_page.dart`.
- Tiada pindaan SQL, RLS atau pertukaran peranan dalam pakej ini.

## Keputusan pengujian

| Pengesahan | Lulus |
|---|---:|
| Identiti dan pemilihan dashboard | 4/4 |
| Komponen dashboard | 6/6 |
| Fungsi pentadbiran | 6/6 |
| Paparan dan sesi | 4/4 |
| Technical Officer Regression | 6/6 |
| **Jumlah manual** | **26/26** |

Workflow 1.13A dan 1.13B dilaporkan hijau oleh pemilik projek. Akaun pentadbir berbilang peranan menerima dashboard pentadbir, manakala Test Staff menerima dashboard teknikal dan tidak melihat fungsi pentadbiran. Tiada audit pangkalan data baharu atau ujian bebas oleh penyedia dokumentasi.

## Ringkasan enam dashboard

| Modul | Pengesahan manual |
|---|---:|
| 1.8 Ketua Unit | 28/28 |
| 1.9 Kakitangan Teknikal | 20/20 |
| 1.10 Pembantu Tadbir | 24/24 |
| 1.11 Penghantar Surat | 28/28 |
| 1.12 Pembantu Kewangan | 35/35 |
| 1.13 Pentadbir Sistem | 26/26 |
| **Jumlah** | **161/161** |

Jumlah ialah pengesahan berperingkat oleh pemilik projek, bukan pengujian serentak kesemua dashboard pada versi akhir.

## Had dan kerja tertangguh

- Statistik pengguna langsung, pemantauan sesi, pusat audit keseluruhan dan pemantauan keselamatan sebenar belum disambungkan. Tetapan sistem menunggu Modul 1.15.
- Penyeragaman permission sebenar dashboard terdahulu, pemilihan dashboard berbilang peranan, regresi Ketua Unit dan sesi lama masih tertunggak.
- Pengoptimuman visual dan responsif Modul 1.16, PWA 1.17 dan regresi menyeluruh 1.18 kekal dalam roadmap.
- Semua release gates terdahulu, termasuk sekatan pendaftaran biasa kakitangan, kekal terpakai. Penutupan teknikal bukan kelulusan penggunaan rasmi atau pensijilan keselamatan.

## Checkpoint seterusnya

Modul 1.14 — Pusat Notifikasi: asas paparan notifikasi dalam aplikasi. Keperluan notifikasi penghantaran surat kepada Pembantu Tadbir, penyedia dan PIC, serta Inden dan EFT kepada PIC kekal dalam roadmap. Pencetus operasi sebenar, penguatkuasaan penerima dan pencegahan pendua perlu dilaksanakan melalui backend fasa berkaitan. Penutupan dokumentasi disahkan selepas kedua-dua fail disimpan dan workflow dilaporkan hijau.
