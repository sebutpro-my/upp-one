# UPP ONE — Module 1.11 Closure

**Tarikh:** 13 Disember 2026  
**Status:** Selesai dalam skop pembangunan; commit dokumentasi menunggu pengesahan pemilik projek.

## Skop dan hasil

- 1.11A: Dashboard Penghantar Surat menggunakan Design System, empat kad penghantaran, senarai penghantaran, tugasan, panel pengesahan dan notifikasi serta tindakan pantas. Statistik belum tersedia menggunakan —, bukan sifar.
- 1.11B: Integrasi Managed Session mengikut keutamaan unit_head, system_admin, technical_officer, administration, operational_support dan paparan sementara. Permission sebenar digunakan untuk paparan tindakan penghantaran; tiada permission tambahan diberikan. Tindakan operasi masih dinyahaktifkan.
- 1.11C-1: Pengujian langsung, pemulihan peranan dan regresi dilaporkan lulus.

## Rekod fail

- Baharu: `lib/pages/operational_support_dashboard_page.dart`.
- Dikemas kini: `lib/pages/managed_session_page.dart`.
- Tiada pindaan SQL, RLS, Edge Function atau Secrets dalam pakej ini.

## Keputusan pengujian

| Pengesahan | Lulus |
|---|---:|
| Identiti dan kawalan akses | 4/4 |
| Komponen dashboard | 4/4 |
| Paparan pengesahan dan notifikasi | 6/6 |
| Fungsi dan paparan | 6/6 |
| Role Restoration | 4/4 |
| Admin Regression | 4/4 |
| **Jumlah manual** | **28/28** |

Workflow 1.11A dan 1.11B dilaporkan hijau. Test Staff ditukar sementara kepada operational_support dan dipulihkan kepada technical_officer sahaja melalui Pengurusan Kakitangan berdasarkan pengesahan pemilik projek. Ujian manual bukan pengujian automatik bebas; tiada audit pangkalan data baharu.

## Keperluan tambahan yang dipersetujui

Surat boleh disediakan Pembantu Tadbir atau Penolong Jurutera. Fasa 2 mesti merekodkan penyedia, PIC dan penghantar ditugaskan. Selepas status berjaya, gagal, tertangguh atau penghantaran semula berjaya disimpan, backend menjana notifikasi dalam aplikasi kepada Pembantu Tadbir berkenaan, penyedia dan PIC yang dibenarkan. Status menunggu/dalam penghantaran tidak memerlukan notifikasi. Nyahpendua penerima dan peristiwa, hadkan kemas kini kepada medan penghantaran dan rekod ditugaskan, serta semak akses kepada butiran dan bukti penerimaan. Rekod tarikh/masa, penerima, bukti jika berkenaan, catatan dan sebab kegagalan/kelewatan. Pusat Notifikasi 1.14 menyediakan asas paparan; Fasa 9 menguji integrasi dan kawalan tambahan. Push notification ditangguhkan; sasaran kos RM0 bukan jaminan.

## Had dan kerja tertangguh

- Tiada penghantaran notifikasi sebenar diuji. Data operasi dan penguatkuasaan skop rekod menunggu Fasa 2.
- Penyeragaman permission tindakan dashboard terdahulu, regresi khusus Ketua Unit, pembatalan sesi lama, kombinasi peranan dan responsif menyeluruh masih tertunggak.
- Pengoptimuman visual 1.16 dan regresi 1.18; semua release gates terdahulu kekal terpakai. Penutupan teknikal bukan kelulusan penggunaan rasmi atau pensijilan keselamatan.

## Checkpoint seterusnya

Modul 1.12 — Dashboard Pembantu Kewangan. Penutupan dokumentasi disahkan selepas kedua-dua fail disimpan dan workflow dilaporkan hijau.
