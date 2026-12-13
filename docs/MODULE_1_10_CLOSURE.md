# UPP ONE — Module 1.10 Closure

**Tarikh:** 13 Disember 2026  
**Status:** Selesai dalam skop pembangunan; commit dokumentasi menunggu pengesahan pemilik projek.  
**Rujukan:** Master Roadmap V2.0.

## Skop dan hasil

- 1.10A: Dashboard Pembantu Tadbir menggunakan Design System sedia ada dengan penapisan paparan berdasarkan permission. Enam kad surat menyurat, fail dan rekod, tugasan, aktiviti, laporan dan tindakan pantas. Statistik belum tersedia menggunakan —, bukan sifar. Tindakan operasi belum tersedia dinyahaktifkan.
- 1.10B: Integrasi Managed Session; keutamaan unit_head, system_admin, technical_officer, administration, kemudian paparan sementara. Pemilihan dashboard tidak memberi permission tambahan.
- 1.10C-1: Pengujian langsung, pemulihan peranan dan regresi dilaporkan lulus.

## Rekod fail

- Baharu: `lib/pages/administration_dashboard_page.dart`.
- Dikemas kini: `lib/pages/managed_session_page.dart`.
- Tiada pindaan SQL, RLS, Edge Function atau Secrets diperlukan.

## Keputusan pengujian

| Pengesahan | Lulus |
|---|---:|
| Identiti dan kawalan akses | 4/4 |
| Komponen dashboard | 7/7 |
| Fungsi dan paparan | 5/5 |
| Role Restoration | 4/4 |
| Admin Regression | 4/4 |
| **Jumlah manual** | **24/24** |

Workflow 1.10A dan 1.10B dilaporkan hijau. Test Staff ditukar sementara kepada administration melalui Pengurusan Kakitangan dan dipulihkan kepada technical_officer sahaja, berdasarkan pengesahan pemilik projek. Pengujian manual bukan ujian automatik bebas. Tiada audit pangkalan data baharu dilakukan.

## Had dan kerja tertangguh

- Data operasi sebenar, definisi statistik surat dan tindakan pendaftaran/penghantaran menunggu Fasa 2 dan modul berkaitan. Penguatkuasaan akses rekod mesti dibuat pada backend.
- Pengujian khusus sesi lama yang dibatalkan, regresi khusus Ketua Unit selepas integrasi, semua kombinasi peranan dan ujian responsif menyeluruh masih tertunggak.
- Pemilihan dashboard berbilang peranan secara manual belum tersedia. Pengoptimuman visual disasarkan dalam Modul 1.16 dan regresi menyeluruh dalam Modul 1.18.
- Semua release gates terdahulu kekal terpakai. Penutupan teknikal bukan pensijilan keselamatan atau kelulusan penggunaan rasmi.

## Checkpoint seterusnya

Modul 1.11 — Dashboard Penghantar Surat. Gunakan semula Application Shell, Design System dan pemetaan permission sebenar. Penutupan dokumentasi disahkan selepas kedua-dua fail disimpan dan workflow dilaporkan hijau.
