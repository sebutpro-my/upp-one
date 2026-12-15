# UPP ONE — Module 2.4D Closure

**Tarikh:** 16 Disember 2026  
**Status:** Simulation Development Complete — Pending Configuration Restoration and Mandatory Pre-Release Verification.  
**Rujukan:** Master Roadmap V2.0; Smart Development Protocol V1.1.

## Skop dan hasil

Pendaftaran Surat Masuk untuk UPP JAINJ (16 staf), menggunakan data rekaan sahaja. Tiada operasi tulis surat sebenar ke Supabase.

- 2.4D-1: Borang dan validasi; status awal Berdaftar (`registered`).
- 2.4D-2: Integrasi request model dan mutation controller melalui repository simulasi; permission `correspondence.create` dan peranan `administration` bagi pendaftaran.
- 2.4D-3: Pendaftaran simulasi, perlindungan penghantaran berganda, nombor pendaftaran unik dan idempotency tempatan.
- 2.4D-4: Penyelarasan dashboard, senarai, surat terkini, carian, penapis dan pagination.
- 2.4D-5: 29 ujian automatik simulasi.
- 2.4D-6: Penambahbaikan form recovery, main navigation, subpage navigation dan registered record persistence; pembetulan V2 bagi pemadaman rekod ketika profil akses sedang dimuatkan dan pengesahan penyimpanan sebelum kejayaan.

## Pengesahan

| Pakej | Jenis | Dilaporkan lulus |
|---|---|---:|
| 2.4D-5 | Automatik | 29/29 |
| 2.4D-6B-2 | Manual subpage/form/session recovery | 17/17 |
| 2.4D-6A-4B | Manual critical record persistence V2 | 5/5 |
| 2.4D-6B-5 | Manual final registration regression | 26/26 |
| Jumlah | Campuran | 77/77 |

48 ujian manual disahkan secara eksplisit tanpa isu tertunggak dalam pakej akhir. 29 ujian automatik berdasarkan laporan workflow hijau sebelum pindaan recovery; log CI tidak disemak secara bebas. Pakej manual awal yang digantikan tidak dikira sekali lagi. Jumlah Flutter Fasa 2 yang dilaporkan: 188 automatik (berdasarkan workflow), 148 manual, 10 semakan seni bina, keseluruhan 346 pengesahan. Ini bukan peratus kemajuan keseluruhan projek.

## Fail utama terkini

Di bawah `lib/modules/correspondence/`:

- `pages/correspondence_incoming_form_page.dart` — form recovery.
- `pages/correspondence_module_page.dart` — subpage recovery dan integrasi record persistence.
- `pages/correspondence_list_page.dart` — penyelarasan data 2.4D-4.
- `repositories/correspondence_simulated_list.dart` — sumber bacaan simulasi 2.4D-4.
- `repositories/correspondence_simulated_registration.dart` — record persistence V2.
- `repositories/correspondence_form_recovery.dart` dan `form_recovery_storage.dart`, `form_recovery_storage_stub.dart`, `form_recovery_storage_web.dart` — penyimpanan sementara.

Foundation: `lib/pages/managed_session_page.dart` — record persistence correction V2.
Ujian: `test/correspondence/correspondence_simulated_registration_test.dart`.

## Pemulihan konfigurasi (belum disahkan)

Akaun Test Staff asal hanya mempunyai peranan Pegawai Teknikal (`technical_officer`). Peranan Pentadbiran (`administration`) diberikan sementara untuk pengujian. Pemilik projek perlu mengembalikan peranan asal, menyimpan dan mengesahkan konfigurasi selepas login semula. Jangan ubah matriks RBAC atau akaun operasi lain. Penutupan konfigurasi memerlukan pengesahan pemilik projek.

## Had dan syarat pelepasan

- Rekod simulasi menggunakan sessionStorage, bukan pangkalan data kekal. Data tidak disulitkan, terhad kepada data rekaan; pemulihan bergantung pada pelayar dan identiti sesi. Jangan masukkan maklumat rasmi jabatan. Logout mengosongkan rekod simulasi. Polisi penyimpanan input rasmi perlu dinilai dan diluluskan.
- Search/filter persistence dan scroll position persistence belum dilaksanakan. Lampiran, pemilihan nombor fail dan penjanaan automatik nombor pendaftaran belum dilaksanakan.
- Tambah pengujian automatik khusus storage/recovery V2, termasuk storage failure, expiry, revocation, race lifecycle, logout dan pertukaran identiti sebelum pelepasan. Pengesahan manual tidak menggantikan pengujian keselamatan backend.
- Semua syarat Foundation, Modul 2.2 dan Modul 2.3 kekal. CT02 concurrent idempotency dan CT03 concurrent version conflict wajib dalam isolated staging. Tiada fixture committed atau trigger dinyahaktifkan pada projek utama.
- Live signed JWT, live revocation, E2E secure RPC, authorization per rekod/per tindakan, transaksi/idempotency sebenar, outcomeUnknown reconciliation, notifikasi backend, storan dokumen, visual/PWA, ICT dan kelulusan organisasi masih wajib mengikut skop. Tiada pilot atau operasi rasmi dibenarkan.

## Checkpoint seterusnya

Selepas konfigurasi Test Staff dipulihkan dan dokumen ini di-commit, teruskan Modul 2.4E — Pendaftaran Surat Keluar. Gunakan semula mekanisme recovery dan simulasi yang bersesuaian; kontrak surat keluar dan kebenaran tindakan perlu disemak berasingan. Penutupan ini bukan penutupan Fasa 2 atau kelulusan pelepasan produksi.
