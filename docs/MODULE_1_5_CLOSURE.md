
# UPP ONE — MODULE 1.5 CLOSURE

## 1. MAKLUMAT MODUL

- Sistem: UPP ONE
- Modul: 1.5 — Pengurusan Akaun Kakitangan
- Fasa: Fasa 1 — Asas Sistem dan Dashboard
- Tarikh penutupan pengujian: 11 Disember 2026
- Roadmap: Master Roadmap V2.0
- Status: CLOSED — DEVELOPMENT SCOPE
- Edge Function: 1.5C-UI-PILOT-R3
- Pendaftaran umum: DISABLED
- Pilot pendaftaran: DISARMED

Penutupan ini meliputi skop pembangunan
dan pengujian dalam persekitaran semasa.

Ia bukan kelulusan penggunaan rasmi,
pembukaan pendaftaran umum atau
pensijilan keselamatan keseluruhan sistem.

---

## 2. OBJEKTIF MODUL

Menyediakan mekanisme pengurusan akaun
kakitangan yang berpusat, terkawal,
boleh diaudit dan berasaskan peranan.

Pengurusan akaun meliputi:

- Pendaftaran kakitangan.
- Jemputan melalui e-mel.
- Penetapan kata laluan.
- Pengesahan identiti.
- Pengaktifan akaun.
- Penggantungan akaun.
- Penyahaktifan akaun.
- Pengurusan profil kakitangan.
- Pengurusan peranan.
- Pengurusan hierarki penyeliaan.
- Penyimpanan draf pendaftaran.
- Pembatalan sesi autentikasi.
- Sejarah aktiviti akaun.

---

## 3. PENCAPAIAN PEMBANGUNAN

### 3.1 Pengurusan pendaftaran

- [x] Pengesahan data pendaftaran.
- [x] Registration reservation ledger.
- [x] Kawalan Request ID.
- [x] Kawalan Claim ID.
- [x] Pencegahan e-mel berganda.
- [x] Pencegahan claim berganda.
- [x] Authentication binding.
- [x] Trusted application metadata.
- [x] Provisioning profil dan peranan.
- [x] Perlindungan completed replay.
- [x] Mekanisme recovery state.
- [x] Pendaftaran Pilot R2.
- [x] Pendaftaran Pilot R3 melalui UI.

### 3.2 Pengurusan akaun

- [x] Senarai kakitangan.
- [x] Paparan butiran profil.
- [x] Pengemaskinian profil oleh pentadbir.
- [x] Pengurusan jawatan.
- [x] Pengurusan penyelia.
- [x] Pengurusan kawasan penyeliaan.
- [x] Pengaktifan akaun.
- [x] Penggantungan akaun.
- [x] Penyahaktifan akaun.
- [x] Pengurusan peranan.
- [x] Perlindungan akaun pentadbir terakhir.
- [x] Perlindungan pengubahsuaian peranan.
- [x] Sejarah aktiviti akaun.

### 3.3 Pengurusan draf

- [x] Penyimpanan draf pada server.
- [x] Pengasingan draf mengikut pemilik.
- [x] Pemulihan draf.
- [x] Pemadaman draf.
- [x] Revision conflict protection.
- [x] Pilihan penyimpanan automatik.
- [x] Tempoh penyimpanan 24 jam.
- [x] Scheduled cleanup melalui pg_cron.
- [x] Pembatalan akses draf apabila
      sesi atau permission tidak lagi sah.
- [x] Pemadaman draf apabila peranan berubah.

### 3.4 Keselamatan backend

- [x] Row Level Security.
- [x] Session isolation policies.
- [x] Server-side authorization.
- [x] Password session verification.
- [x] Active account verification.
- [x] Live session verification.
- [x] Activation cutoff protection.
- [x] Registration actor hardening.
- [x] Restricted function execution.
- [x] Direct client write protection.
- [x] Shared transaction locking.
- [x] Transactional audit trail.
- [x] Profile atomic rollback.
- [x] Role atomic rollback.
- [x] Draft atomic rollback.
- [x] Concurrent reservation protection.
- [x] Concurrent claim protection.
- [x] Live API session revocation.

---

## 4. REKOD MIGRATION

Migration berkaitan Modul 1.5:

1. 202612090001_staff_directory.sql
2. 202612090002_form_drafts.sql
3. 202612090003_expired_draft_cleanup.sql
4. 202612090004_account_administration.sql
5. 202612090005_registration_actor_activation_cutoff.sql

Migration perlu dikekalkan sebagai
rekod perubahan struktur dan fungsi.

Sebarang pindaan pada masa hadapan
hendaklah menggunakan migration baharu
dan tidak mengubah sejarah migration
yang telah dilaksanakan.

---

## 5. KEPUTUSAN PENGUJIAN

Keputusan berdasarkan pengujian dan
pengesahan yang dilaporkan oleh
pemilik projek.

### 5.1 Package 5D

| Pengujian | Keputusan |
|---|---|
| 5D-1 Registration Reservation | 32/32 LULUS |
| 5D-2A Authorization Review | SELESAI |
| 5D-2B Registration Actor Hardening | LULUS |
| 5D-2C Concurrent Authorization Revocation | DITANGGUH |
| 5D-3 Last Active Administrator | 16/16 LULUS |
| 5D-4 Staff Supervision Hierarchy | 27/27 LULUS |
| 5D-5 Live API Session Revocation | LULUS |
| 5D-6A Profile Atomic Rollback | 8/8 LULUS |
| 5D-6B Role Transaction Integrity | 19/19 LULUS |
| 5D-6C Registration Claim and Concurrency | LULUS |
| 5D-6D Authentication Binding Security | 34/34 LULUS |
| 5D-6E Completed Registration Replay | 13/13 LULUS |
| 5D-6F Final Transaction Integrity Audit | 22/22 LULUS |
| 5D-7 Automatic Draft Cleanup | LULUS |
| 5D-8A Security Configuration Regression | 18/18 LULUS |
| 5D-8B Final Application Regression | 20/20 LULUS |

Bilangan ujian tidak dijumlahkan sebagai
jumlah ujian unik keseluruhan kerana
sebahagian pengesahan mempunyai
liputan yang bertindih.

### 5.2 Live API Session Revocation

Lima jadual diuji menggunakan
access token sebenar melalui API Supabase.

| Keadaan | Rekod dikembalikan |
|---|---:|
| Sebelum penggantungan | 83 |
| Token lama selepas penggantungan | 0 |
| Token lama selepas pengaktifan | 0 |
| Sesi log masuk baharu | 83 |
| Sesi selepas logout | 0 |

Refresh token lama ditolak dengan:

- HTTP status: 400
- Error code: refresh_token_not_found

Logout sesi pengujian:

- HTTP status: 204
- Access selepas logout: disekat
- Pemboleh ubah token: dibersihkan

Final integrity audit: 10/10 LULUS.

Keputusan terhad kepada jadual,
sesi dan keadaan yang diuji.

### 5.3 Concurrent Registration Claim

- Claim pertama: claimed
- Claim kedua: already_claimed
- Tempoh pelaksanaan claim kedua: 20.49 saat
- Claim asal: dikekalkan
- Authentication account dummy: tiada
- Fixture pengujian: dibersihkan

### 5.4 Automatic Draft Cleanup

Scheduled job:

upp-one-expired-draft-cleanup

Schedule:

0 * * * *

Keputusan:

- Cron preflight: LULUS
- Fixture creation: 5/5 LULUS
- Cron execution: 8/8 LULUS
- Cron return message: DELETE 1
- Draf tamat tempoh: dipadam
- Draf masih sah: dikekalkan
- Fixture cleanup: 6/6 LULUS
- Konfigurasi cron asal: dikekalkan

### 5.5 Final Regression

- Security configuration: 18/18 LULUS
- Administrator application: 10/10 LULUS
- Test Staff application: 5/5 LULUS
- User interface: 5/5 LULUS

Jumlah pengesahan regresi akhir:

38/38 LULUS.

---

## 6. FINAL DATABASE BASELINE

Keadaan akhir berdasarkan audit
yang dilaksanakan:

| Komponen | Keadaan |
|---|---:|
| Akaun aktif | 3 |
| Pentadbir aktif | 1 |
| Staff profiles | 2 |
| Completed pilot registrations | 2 |
| Access roles | 8 |
| Access permissions | 56 |
| Role permission mappings | 154 |
| Technical officer permissions | 24 |
| Unfinished registrations | 0 |
| Stored drafts | 0 |

Rekod pengujian sementara yang
disasarkan dalam audit telah dibersihkan.

Tiada perubahan kekal kepada peranan,
profil, constraints atau konfigurasi
cron akibat pengujian rollback.

---

## 7. DEFERRED SECURITY TESTS

Pengujian berikut belum dianggap lulus.

### 7.1 Concurrent authorization revocation

- Pengujian penarikan permission ketika
  operasi pendaftaran menunggu lock.
- Pengujian dilakukan dalam staging
  tanpa memberikan permission sementara
  secara kekal kepada akaun sebenar.

### 7.2 External service failure

- Kegagalan sebenar Supabase Auth invitation.
- Timeout selepas penciptaan akaun Auth.
- Kehilangan respons HTTP selepas claim.
- Kehilangan respons HTTP selepas provisioning.
- Kegagalan merekodkan recovery state.

### 7.3 Authentication binding coverage

- Metadata pengguna biasa tanpa
  trusted application metadata.
- Akaun Auth tanpa invited_at.
- Pemulihan dengan Target User ID sah.
- Kegagalan provisioning selepas
  authentication binding yang sah.

### 7.4 Edge Function follow-up

- Semakan finite timestamp bagi claimed_at.
- Pengendalian claim committed tetapi
  respons tidak diterima.
- Prosedur rekonsiliasi apabila
  mark_recovery tidak dapat dilaksanakan.
- Pengesahan semula aliran recovery
  melalui pengujian perkhidmatan sebenar.

Semua perkara ini perlu diselesaikan
atau dinilai secara rasmi sebelum
pendaftaran umum dibuka.

Pendaftaran umum tidak merujuk kepada
pendaftaran orang awam.

Ia merujuk kepada pengaktifan fungsi
pendaftaran biasa bagi kakitangan UPP
yang dibenarkan oleh pentadbir.

---

## 8. FAILURE RECOVERY POLICY

### reserved

Permintaan boleh melalui proses claim
biasa selepas pengesahan yang diperlukan.

### processing

Jangan menghantar semula jemputan
secara automatik.

Siasat keadaan pemprosesan dan
identiti Auth berkaitan.

### auth_created

Identiti Auth mesti disahkan semula
sebelum provisioning diteruskan.

### recovery_required

Jika Target User ID tersedia dan sah,
proses completion boleh dipertimbangkan.

Jika Target User ID tidak tersedia,
rekonsiliasi manual diperlukan.

### completed

Pulangkan keputusan sedia ada tanpa
mewujudkan akaun atau profil berganda.

### Larangan

- Jangan melakukan binding berdasarkan
  alamat e-mel sahaja.
- Jangan menghantar semula jemputan
  secara membuta tuli.
- Jangan memadam akaun Auth secara
  automatik apabila berlaku kegagalan.
- Jangan mengubah ledger sebenar tanpa
  pengesahan dan prosedur yang diluluskan.

---

## 9. RELEASE CONTROL

Konfigurasi yang perlu dikekalkan:

REGISTRATION_ENABLED = false

UPP_ONE_UI_PILOT_ARMED = false

Pembukaan fungsi pendaftaran biasa
memerlukan pengesahan berasingan.

Modul ini tidak memberikan kelulusan
untuk penggunaan rasmi kerajaan
atau penyimpanan data rasmi kerajaan.

Pelaksanaan rasmi masih tertakluk
kepada kelulusan pihak berkuasa
dan semakan ICT yang berkaitan.

---

## 10. MODULE CLOSURE DECISION

Modul 1.5 ditutup bagi skop pembangunan
dan pengujian semasa.

Fungsi yang telah disahkan lulus boleh
digunakan sebagai asas pembangunan
modul seterusnya.

Pengujian tertunggak dikekalkan sebagai
release gates dan tidak dianggap selesai.

Tiada perubahan skop Master Roadmap V2.0.

---

## 11. NEXT DEVELOPMENT CHECKPOINT

Modul seterusnya:

1.6 — Profil Kakitangan

Objektif:

- Menggunakan semula staff profile
  yang telah dibangunkan.
- Menyediakan paparan profil pengguna.
- Menyediakan kawalan pengemaskinian
  profil mengikut permission.
- Mengekalkan keselamatan dan audit.
- Menyediakan asas identiti pengguna
  untuk navigasi dan dashboard.

Pembangunan hendaklah mengikut
Smart Development Protocol V1.1.

---

UPP ONE

Satu Sistem. Satu Pusat Data. Satu Pengurusan.
