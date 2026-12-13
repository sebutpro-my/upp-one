# UPP ONE — Module 1.9 Closure

**Tarikh:** 13 Disember 2026  
**Status:** Selesai dalam skop pembangunan; commit dokumentasi menunggu pengesahan pemilik projek.  
**Rujukan:** Master Roadmap V2.0.

## Skop dan hasil

- 1.9A: Dashboard Kakitangan Teknikal menggunakan Design System sedia ada dan penapisan paparan berdasarkan permission. Ringkasan tugasan sendiri, surat dalam tindakan, projek seliaan, fail dan dokumen, keutamaan tindakan, kewangan, aktiviti, laporan dan tindakan pantas Profil Saya. Simbol — menunjukkan data belum tersedia, bukan sifar.
- 1.9B: Integrasi dashboard dalam Managed Session dan Application Shell. Keutamaan pemilihan dashboard: Ketua Unit, Pentadbir Sistem, kemudian Pegawai Teknikal; peranan lain menggunakan paparan sementara. Pemilihan dashboard tidak memberikan permission tambahan.
- 1.9C: Pengujian langsung dan regresi Pentadbir Sistem dilaporkan lulus.

## Rekod fail

- Baharu: `lib/pages/technical_dashboard_page.dart`.
- Dikemas kini: `lib/pages/managed_session_page.dart`.
- Tiada perubahan SQL, RLS, peranan pengguna, Edge Function atau Secrets diperlukan dalam modul ini.

## Keputusan pengujian

| Pengesahan | Lulus |
|---|---:|
| Identiti dan navigasi Test Staff | 3/3 |
| Komponen dashboard | 7/7 |
| Fungsi dan paparan | 5/5 |
| Pentadbir Sistem Regression | 5/5 |
| **Jumlah manual** | **20/20** |

Workflow 1.9A dan 1.9B dilaporkan hijau. Keputusan ujian manual disahkan pemilik projek, bukan ujian automatik bebas. Akaun Test Staff menggunakan peranan technical_officer tanpa pertukaran peranan. Akaun Pentadbir Sistem yang turut mempunyai technical_officer tidak menerima Dashboard Kakitangan Teknikal dalam pengujian tersebut. Tiada audit pangkalan data baharu dilakukan.

## Had dan kerja tertangguh

- Dashboard ialah asas paparan, bukan dashboard operasi dengan data langsung. Penguatkuasaan skop rekod mengikut PIC dan penyelia perlu dilaksanakan pada backend apabila modul operasi tersedia.
- Regresi khusus Dashboard Ketua Unit selepas integrasi 1.9 belum disahkan secara berasingan. Ujian semua kombinasi peranan, pembatalan akses khusus dashboard baharu dan pengujian responsif menyeluruh masih tertunggak.
- Pemilihan dashboard berbilang peranan secara manual belum tersedia. Pengoptimuman visual disasarkan untuk Modul 1.16; regresi menyeluruh dalam Modul 1.18.
- Semua release gates terdahulu kekal terpakai. Penutupan teknikal bukan pensijilan keselamatan atau kelulusan penggunaan rasmi.

## Checkpoint seterusnya

Modul 1.10 — Dashboard Pembantu Tadbir. Gunakan semula Application Shell, Design System dan pemetaan permission sebenar. Dokumentasi penutupan disahkan selepas kedua-dua fail disimpan dan workflow dilaporkan hijau.
