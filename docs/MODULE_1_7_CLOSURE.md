# UPP ONE — Module 1.7 Closure

**Tarikh:** 12 Disember 2026  
**Status:** Selesai dalam skop pembangunan; commit dokumentasi menunggu pengesahan pemilik projek.  
**Rujukan:** Master Roadmap V2.0.

## Skop dan hasil

- 1.7A: Audit Supabase menunjukkan 8 peranan, 56 permission, 154 pemetaan, 3 akaun aktif pada masa audit dan 6 fungsi keselamatan. Tiada pindaan SQL dalam modul ini.
- 1.7B–D: Application Shell, sidebar desktop, header, menu pengguna, drawer dan navigasi bawah mudah alih. Breakpoint 1024 logical pixels.
- 1.7E: Penapisan menu mengikut AccessPolicy di dalam SessionGuard dan AccessGuard; modul belum tersedia tidak boleh dibuka. Menu pengguna berada dalam widget tree terlindung.
- 1.7F: Identiti daripada MyStaffProfileService, nama paparan, inisial dan label peranan; dimuat semula apabila destinasi berubah. Tiada penyimpanan profil baharu pada peranti.
- 1.7G: Regresi desktop dan keselamatan identiti disahkan pemilik projek.

## Rekod fail

Baharu:

- `lib/core/models/app_navigation_item.dart`
- `lib/widgets/navigation/app_sidebar.dart`
- `lib/widgets/navigation/app_header.dart`
- `lib/widgets/navigation/app_mobile_navigation.dart`
- `lib/pages/application_shell_page.dart`

Dikemas kini: `lib/pages/managed_session_page.dart`. Fail header dan shell baharu turut melalui beberapa revisi. `authentication_success_page.dart`, `main.dart` dan `user_permission.dart` dikekalkan. Pembetulan lokasi sidebar dan lint curly braces dilaporkan lulus CI.

## Pengesahan manual

| Pakej | Pengesahan | Lulus |
|---|---|---:|
| 1.7E-3 | Pentadbir Sistem — iPhone | 14/14 |
| 1.7E-4 | Test Staff — iPhone | 17/17 |
| 1.7E-5 | Access Revocation & Account Recovery | 12/12 |
| 1.7F-2 | User Identity & Synchronization | 16/16 |
| 1.7G-1 | Desktop Navigation Regression | 16/16 |
| 1.7G-2 | Identity Security Regression | 10/10 |
| | **Jumlah** | **85/85** |

Keputusan berdasarkan pengesahan pemilik projek, bukan 85 ujian automatik bebas. Workflow pembangunan dilaporkan hijau. Nama Test Staff dikembalikan kepada Test Officer dalam ujian penyelarasan; akaun diaktifkan semula dan sesi baharu diuji dalam regresi keselamatan. Tiada pengesahan pangkalan data akhir berasingan dilakukan dalam modul ini.

## Had dan kawalan pelepasan

- Dashboard sebenar mengikut peranan, modul operasi, notifikasi dan tetapan masih tertakluk kepada roadmap.
- Penapisan UI tidak memberikan permission dan tidak menggantikan penguatkuasaan server.
- Liputan semua peranan/kombinasi peranan, semua saiz peranti, perubahan permission dan respons rangkaian serentak belum disahkan secara menyeluruh.
- Release gates terdahulu Modul 1.5 dan 1.6 kekal terpakai. Penutupan teknikal bukan pensijilan keselamatan atau kelulusan penggunaan rasmi.
- Tiada perubahan skop, SQL, RLS, Edge Function atau Secrets dirancang dalam modul ini.

## Checkpoint seterusnya

Modul 1.8 — Dashboard Ketua Unit. Gunakan Application Shell, Design System dan kawalan akses sedia ada. Paparkan hanya data yang tersedia dan dibenarkan; jangan cipta statistik operasi rekaan. Penutupan dokumentasi disahkan selepas kedua-dua fail disimpan dan workflow terkini dilaporkan hijau.
