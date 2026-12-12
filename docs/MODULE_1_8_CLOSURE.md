# UPP ONE — Module 1.8 Closure

**Tarikh:** 12 Disember 2026  
**Status:** Selesai dalam skop pembangunan; commit dokumentasi menunggu pengesahan pemilik projek.  
**Rujukan:** Master Roadmap V2.0.

## Skop dan hasil

- 1.8A: Seni bina dashboard, kontrak paparan data dan pemetaan permission; semakan komponen Design System sedia ada.
- 1.8B: Dashboard Ketua Unit responsif menggunakan AppStatCard, AppCard, AppStatusBadge dan tema sedia ada. Panel ringkasan operasi, perhatian, peruntukan, kakitangan, aktiviti serta tindakan pantas mengikut permission. Tiada statistik operasi rekaan; simbol — bermaksud data belum tersedia, bukan sifar.
- 1.8C: Integrasi dalam Application Shell terlindung. Dashboard Ketua Unit dipilih untuk peranan unit_head tertakluk kepada dashboard.view. Pengguna lain menggunakan dashboard sementara. Pemilihan dashboard tidak memberi permission tambahan.
- 1.8D: Regresi fungsi dan pemulihan peranan disahkan pemilik projek.

## Rekod fail

- Baharu: `lib/pages/unit_head_dashboard_page.dart`.
- Dikemas kini: `lib/pages/managed_session_page.dart`.
- Tiada pindaan migration, RLS, fungsi pengurusan peranan, Edge Function atau Secrets dilaporkan dalam modul ini.

## Pengujian

| Pakej | Pengesahan | Lulus |
|---|---|---:|
| 1.8C-2C | Live Dashboard Ketua Unit | 18/18 |
| 1.8D-1 | Test Staff Role Restoration | 6/6 |
| 1.8D-1 | Pentadbir Sistem Regression | 4/4 |
| | **Jumlah manual** | **28/28** |

Keputusan dilaporkan pemilik projek, bukan ujian automatik bebas. Workflow pembangunan dilaporkan hijau. Screenshot Light Mode dan Dark Mode menunjukkan bahagian atas dashboard pada iPhone; semakan visual terhad kepada bahagian yang kelihatan. Tiada pengesahan desktop khusus Dashboard Ketua Unit dilaporkan.

## Kawalan peranan dan pemulihan

- Semakan definisi RPC mengesahkan `unit_head` dan `system_admin` ialah peranan terlindung. Polisi RPC tidak diubah.
- Pemberian sementara `unit_head` kepada Test Staff dan pemulihan kepada `technical_officer` dilakukan melalui transaksi pentadbiran SQL, bukan RPC biasa. Skrip menggunakan advisory lock, pemeriksaan sasaran, kemas kini activation cutoff, pembatalan sesi dan operasi audit khas `test_unit_head_assignment_sql` serta `test_unit_head_restoration_sql`. UUID akaun pentadbir dalam rekod ialah rujukan, bukan bukti sesi aplikasi melaksanakan operasi SQL. Rekod audit tidak disemak secara berasingan selepas transaksi.
- Hasil SQL selepas pemulihan: ketiga-tiga akaun aktif; Pentadbir Sistem kekal `system_admin` dan `technical_officer` (9 sesi, 0 draf); Test Staff kembali `technical_officer` (0 sesi, 0 draf pada masa semakan), nama UPP ONE Test Staff, nama paparan Test Officer, jawatan pj; UI Pilot kekal `technical_officer` (1 sesi, 0 draf). Log masuk baharu Test Staff dan sekatan dashboard Ketua Unit disahkan melalui regresi. Bilangan sesi ialah snapshot, bukan jaminan keadaan semasa.
- Ujian pembatalan sesi Ketua Unit yang masih aktif tidak dijalankan secara berasingan dalam modul ini; prosedur pemulihan mengarahkan log keluar dahulu. Release gates terdahulu kekal terpakai.

## Had dan kerja tertangguh

- Sambungan statistik dan aktiviti sebenar mengikut fasa operasi; tiada metrik kakitangan sebenar dipaparkan lagi.
- Aduan dan baik pulih menunggu polisi permission khusus; notifikasi, pilihan dashboard berbilang peranan, dashboard Pengurusan/Pemerhati serta peranan lain belum lengkap.
- Pemadatan ruang pengenalan dan kad statistik pada telefon disasarkan untuk Modul 1.16; label pembangunan dan notis data dikemas kini apabila sesuai. Tiada pembetulan kosmetik dibuat dalam modul ini.
- Ujian semua kombinasi peranan, respons serentak, semua saiz peranti dan penguatkuasaan akses sumber data masa depan belum lengkap. Penutupan teknikal bukan pensijilan keselamatan atau kelulusan penggunaan rasmi. Release gates Modul 1.5–1.7 kekal terpakai.

## Checkpoint seterusnya

Modul 1.9 — Dashboard Kakitangan Teknikal. Gunakan semula komponen dan Application Shell, dengan permission sebenar serta paparan data yang jujur. Dokumentasi penutupan disahkan selepas kedua-dua fail disimpan dan workflow dilaporkan hijau.
