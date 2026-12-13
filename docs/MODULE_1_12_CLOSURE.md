# UPP ONE — Module 1.12 Closure

**Tarikh:** 13 Disember 2026  
**Status:** Selesai dalam skop pembangunan; commit dokumentasi menunggu pengesahan pemilik projek.

## Skop dan hasil

- 1.12A: Dashboard Pembantu Kewangan, ringkasan peruntukan, pemantauan kewangan, Inden Kerja, EFT, keutamaan tindakan dan tindakan pantas. Statistik belum tersedia menggunakan —, bukan sifar.
- 1.12B: Integrasi Managed Session dengan keutamaan unit_head, system_admin, technical_officer, administration, operational_support, finance, kemudian paparan sementara. Permission sebenar digunakan untuk dashboard kewangan tanpa pemberian permission baharu.
- 1.12C-1: Pengujian langsung, pemulihan peranan dan regresi dilaporkan lulus. Fungsi operasi masih dinyahaktifkan.

## Rekod fail

- Baharu: `lib/pages/finance_dashboard_page.dart`.
- Dikemas kini: `lib/pages/managed_session_page.dart`.
- Tiada pindaan SQL, RLS, Edge Function atau Secrets dalam pakej ini.

## Keputusan pengujian

| Pengesahan | Lulus |
|---|---:|
| Identiti dan kawalan akses | 4/4 |
| Ringkasan kewangan | 4/4 |
| Pengurusan Inden Kerja | 6/6 |
| Pengurusan Bayaran & EFT | 6/6 |
| Fungsi dan paparan | 7/7 |
| Role Restoration | 4/4 |
| Admin Regression | 4/4 |
| **Jumlah manual** | **35/35** |

Workflow 1.12A dan 1.12B dilaporkan hijau. Test Staff ditukar sementara kepada finance dan dipulihkan kepada technical_officer sahaja melalui Pengurusan Kakitangan berdasarkan pengesahan pemilik projek. Tiada audit pangkalan data baharu atau pengujian automatik bebas oleh penyedia dokumentasi.

## Keperluan tambahan dipersetujui

### Inden Kerja
Selepas SST diserahkan, pejabat menerima dokumen kontraktor termasuk insurans kerja, akuan sumpah dan penyata bank. Pantau kelengkapan dan semakan dokumen, kemudian Pembantu Kewangan menjana inden melalui sistem rasmi sebelum kerja di tapak. Daftar inden rasmi dalam UPP ONE bersama projek, nombor, tarikh, nilai, kontraktor dan dokumen; PIC diperoleh daripada rekod projek. Maklumkan PIC selepas rekod dan dokumen berjaya tersedia. Sediakan peringatan apabila dokumen lengkap tetapi inden belum dikeluarkan. Status bacaan PIC berasingan daripada status inden rasmi.

### EFT Bayaran
Selepas bayaran dilepaskan oleh bank berdasarkan rekod rasmi, Pembantu Kewangan mendaftarkan EFT rasmi kepada rekod bayaran projek. Sokong bayaran kemajuan dan muktamad, beberapa EFT bagi projek yang sama, rujukan, tarikh, amaun serta sejarah dokumen tanpa menimpa rekod lama atau menggandakan bayaran. PIC menerima notifikasi dan boleh menyemak serta memuat turun EFT projek ditugaskan untuk diserahkan kepada kontraktor melalui saluran dibenarkan. Muat naik EFT sahaja bukan pengesahan bayaran rasmi.

### Integrasi dan keselamatan
- Modul 1.14: asas Pusat Notifikasi; Fasa 3: penyimpanan dokumen terhad; Fasa 5: SST, dokumen kontraktor dan status inden; Fasa 6: pendaftaran inden, EFT, rekod bayaran dan pencetus notifikasi; Fasa 8: laporan; Fasa 9: pengujian integrasi dan keselamatan.
- Panel Dokumen & Bayaran Projek Saya untuk kakitangan teknikal apabila modul operasi disambungkan.
- Backend menentukan penerima PIC, menguatkuasakan skop rekod dan medan, mencegah notifikasi berulang, mengaudit muat naik, pindaan, penggantian dan muat turun. Tiada pautan awam; Google Drive/OneDrive tertakluk kepada pengesahan identiti, akses dan kelulusan. Tiada akaun kontraktor dalam skop semasa.
- Bezakan peruntukan, komitmen, perbelanjaan, baki komitmen dan baki peruntukan selepas bayaran. Formula sebenar dimuktamadkan dalam Fasa 6. UPP ONE bukan pengganti sistem kewangan rasmi.

## Had dan kerja tertangguh

- Inden, EFT, data kewangan, muat naik/muat turun dan notifikasi sebenar belum aktif atau diuji.
- Penyeragaman permission dashboard terdahulu, regresi khusus Ketua Unit, pembatalan sesi lama, kombinasi peranan dan responsif menyeluruh masih tertunggak.
- Pengoptimuman visual 1.16 dan regresi 1.18; semua release gates terdahulu kekal terpakai. Penutupan teknikal bukan kelulusan penggunaan rasmi atau pensijilan keselamatan.

## Checkpoint seterusnya

Modul 1.13 — Dashboard Pentadbir Sistem. Penutupan dokumentasi disahkan selepas kedua-dua fail disimpan dan workflow dilaporkan hijau.
