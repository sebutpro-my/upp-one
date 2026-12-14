# UPP ONE — Module 1.14 Closure

**Tarikh:** 14 Disember 2026  
**Status:** Selesai dalam skop pembangunan; commit dokumentasi menunggu pengesahan pemilik projek.

## Skop dan hasil

- 1.14A: Seni bina notifikasi dalam aplikasi sahaja, penerima berasaskan identiti pengguna, kategori dan keutamaan, deduplikasi dan polisi akses.
- 1.14B: `private.notifications`, RLS aktif tanpa polisi akses terus, 14 constraints dan 5 indexes; empat RPC awam berstatus SECURITY DEFINER dan satu helper private berstatus SECURITY INVOKER, semuanya milik postgres dengan search_path kosong.
- 1.14C: Model dan service Flutter, semakan identiti sesi sebelum/selepas RPC, timeout 20 saat, pengesahan respons dan cursor timestamp asal bersama ID.
- 1.14D: Pusat Notifikasi dengan ringkasan, penapis semua/belum dibaca dan kategori, pagination 20 rekod, tanda satu/semua dibaca, paparan kosong/loading/ralat. Pautan sumber belum aktif.
- 1.14E: Header loceng dan badge, integrasi Application Shell, polling ringkasan setiap 60 saat ketika foreground di luar pusat notifikasi, refresh apabila resume, pengasingan sesi dan pengekalan halaman asal. Badge tidak menunjukkan sifar palsu ketika status tidak diketahui. Pembetulan lint shell dilaporkan hijau.
- 1.14F: Pengujian langsung, persistence, pengasingan penerima, polling/lifecycle, penggantungan dan pengaktifan semula Test Staff, pembersihan tepat 31 rekod simulasi dan regresi keadaan kosong.
- 1.14G: Pengarkiban migration foundation dan secure RPC (workflow hijau dilaporkan pemilik projek); dokumentasi penutupan dan roadmap.

## Kontrak keselamatan

`private.require_notification_access()` menyemak auth.uid(), sesi dibenarkan, akaun layak dan permission dashboard.view. Empat RPC berikut hanya diberikan EXECUTE kepada authenticated (selain pemilik postgres):

| RPC | Fungsi |
|---|---|
| `get_my_notification_summary()` | Jumlah dan belum dibaca milik pengguna |
| `list_my_notifications(...)` | Senarai sendiri, penapis dan cursor deterministik |
| `mark_my_notification_read(uuid)` | Tanda satu rekod sendiri; idempotent |
| `mark_all_my_notifications_read()` | Tanda semua rekod sendiri yang belum dibaca |

Tiada akses terus jadual/kolum kepada anon, authenticated atau service_role; tiada EXECUTE RPC kepada PUBLIC, anon atau service_role. Helper tidak diberikan EXECUTE kepada authenticated. Mutasi menggunakan advisory transaction lock 15002001 dan semakan akses semula selepas lock. Rekod milik pengguna lain dan ID tidak wujud memberikan respons tidak tersedia yang sama. Pentadbir tidak diberikan akses khas membaca notifikasi pengguna lain.

## Rekod fail

- `supabase/migrations/202612130001_notifications_foundation.sql`
- `supabase/migrations/202612130002_notifications_secure_rpc.sql` (definisi daripada eksport Supabase, privilege ditetapkan semula secara eksplisit)
- `lib/core/models/app_notification.dart`
- `lib/core/services/notification_service.dart`
- `notification_centre_page.dart`, `app_header.dart`, `lib/pages/application_shell_page.dart` — integrasi UI; shell menggunakan FIX-1 terakhir.
- `docs/MODULE_1_14_CLOSURE.md` dan `docs/ROADMAP.md`.

Migration diarkibkan sahaja untuk database sedia ada; jangan jalankan semula secara membuta tuli. Pemasangan bersih dalam staging belum disahkan.

## Keputusan pengujian

| Pengesahan backend/database | Lulus |
|---|---:|
| Seni bina, database, RPC dan ujian keselamatan backend terdahulu | 179/179 |
| 1.14F-4A Persistence | 15/15 |
| 1.14F-4B Polling fixtures (semakan nilai hasil SQL) | 6/6 |
| 1.14F-5A Cleanup (semakan hasil SQL) | 7/7 |
| 1.14F-5B-1 Final integrity | 24/24 |
| **Jumlah backend/database** | **231/231** |

| Pengesahan manual aplikasi | Lulus |
|---|---:|
| 1.14F-1 Empty State & Navigation | 24/24 |
| 1.14F-3 Live Functional Testing | 41/41 |
| 1.14F-4B-3 Polling & Lifecycle | 17/17 |
| 1.14F-4C Session Revocation & Security | 22/22 |
| 1.14F-5B-2 Final Empty State | 8/8 |
| **Jumlah manual** | **112/112** |

**Jumlah terkumpul: 343/343 pengesahan lulus.** Angka ini menggabungkan semakan berulang, hasil SQL dan ujian manual yang dilaporkan pemilik projek; bukan 343 ujian automatik bebas atau pensijilan keselamatan. Workflow migration dilaporkan hijau; repository dan PostgreSQL tidak diaudit secara bebas oleh penyedia dokumentasi.

## Baseline selepas pembersihan

| Komponen | Keadaan akhir |
|---|---|
| Rekod notifikasi / belum dibaca | 0 / 0 |
| Rekod simulasi dipadam | 31 |
| Akaun aktif | 3 |
| System Admin | system_admin + technical_officer |
| Test Staff dan UI Pilot | technical_officer masing-masing |
| Roles / permissions / role-permission assignments | 8 / 56 / 154 |
| Fungsi notifikasi | 5 (4 RPC + 1 helper) |
| Constraints / indexes | 14 / 5 |
| RLS / polisi akses langsung | Aktif / 0 |

Rekod audit penggantungan dan pengaktifan semula dikekalkan; pembersihan hanya menyasarkan rekod notifikasi simulasi.

## Had, kerja tertangguh dan release gates

- Pencetus sebenar belum tersedia. Penjanaan melalui backend dipercayai selepas tindakan sumber berjaya, pengesahan penerima, deduplikasi dan semakan akses sumber perlu dilaksanakan dalam modul berkaitan. Tiada API penghantaran bebas oleh pengguna.
- Fasa 2: surat masuk kepada PIC; status penghantaran berjaya/gagal/lewat kepada Pembantu Tadbir, penyedia dan PIC yang berkenaan, tanpa duplikasi. Fasa 6: Inden Kerja dan EFT tersedia kepada PIC projek. Tugasan, projek, kelulusan dan kecemasan menunggu modul sumber masing-masing.
- Pautan rekod sumber, polisi tempoh simpanan, penapis tarikh dan mekanisme pembersihan operasi belum dilaksanakan. Push, WhatsApp, e-mel dan realtime bukan skop semasa.
- Replay token lama secara langsung terhadap empat RPC, transaksi serentak, trafik RPC semasa background, ujian kegagalan rangkaian menyeluruh dan pemasangan migration bersih dalam staging belum disahkan sepenuhnya. Pengujian lifecycle yang lulus hanya mengesahkan tingkah laku aplikasi yang diperhatikan.
- Semua release gates terdahulu kekal terpakai, termasuk sekatan pendaftaran biasa, pilot disarmed, pengujian regresi menyeluruh dan kelulusan ICT sebelum penggunaan rasmi. Tiada data operasi sebenar dibenarkan tanpa kelulusan dan kawalan berkaitan.

## Checkpoint seterusnya

Modul 1.15 — Tetapan Aplikasi. Kemajuan Fasa 1 selepas commit penutupan: 14/18 modul (77.8%). Baki: 1.15 Tetapan Aplikasi, 1.16 Paparan Responsif, 1.17 Pengoptimuman PWA, 1.18 Ujian Regresi Fasa 1. Master Roadmap V2.0 dan skop dalaman UPP ONE tidak berubah.
