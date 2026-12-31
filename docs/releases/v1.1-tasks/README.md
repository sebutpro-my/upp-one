# UPP ONE V1.1 — Modul Tugasan (Fasa 4, versi pertama)

## Peraturan akses (tiada perubahan pada peranan sedia ada)
| Tindakan | Siapa |
|---|---|
| Cipta, kemas kini butiran, batal | Ketua Unit |
| Tukar PIC | Ketua Unit, Pengurusan |
| Kemas kini kemajuan, hantar untuk pengesahan | PIC tugasan itu sahaja |
| Kembalikan kepada PIC | Ketua Unit, Pengurusan |
| Sahkan selesai | Ketua Unit |
| Lihat semua tugasan | Ketua Unit, Pengurusan |
| Lihat tugasan sendiri | PIC |

- Satu tugasan mempunyai seorang PIC. Ketua Unit tidak boleh menjadi PIC, supaya
  tiada sesiapa mengesahkan kerjanya sendiri.
- PIC mesti akaun aktif yang mempunyai profil kakitangan.
- Pemerhati boleh membuka menu tetapi tidak melihat sebarang tugasan.
- "Lewat" dikira ikut waktu Malaysia dan berhenti apabila tugasan dihantar.
- Tugasan selesai atau dibatalkan tidak boleh dibuka semula. Sejarah tidak boleh dipadam.

## Belum termasuk
Kalendar, Kanban, statistik beban kerja, pautan ke surat/projek, peringatan
automatik sebelum tarikh akhir, dan angka tugasan pada dashboard peranan.

## Pemasangan
1. Pastikan `main` di GitHub masih sama dengan salinan yang digunakan untuk pakej
   ini. Jika ada perubahan pada `deploy-web.yml`, `app_navigation_item.dart` atau
   `managed_session_page.dart`, berhenti dan gabungkan secara manual.
2. **Supabase STAGING**: jalankan `supabase/migrations/20261231000100_tasks_foundation.sql`
   sekali, kemudian `supabase/tests/20261231000100_tasks_foundation_test.sql`.
   Jangkaan: `T01-T17 PASS` dan `0` akaun ujian. Jika ada ralat, berhenti.
   Jangan sekali-kali jalankan fail ujian di Production.
3. **GitHub**: cipta branch `release/upp-one-v1.1-tasks` daripada `main`. Masukkan
   semua fail pakej mengikut laluan asal; `deploy-web.yml` paling akhir.
4. Tunggu "Build and Deploy UPP ONE" hijau. Langkah ini tidak deploy apa-apa.
5. **Supabase PRODUCTION**: selepas semakan, jalankan migration yang sama sekali,
   kemudian `docs/releases/v1.1-tasks/verify_production.sql`.
6. Merge ke `main`. Jalankan workflow secara manual dengan `deploy_production`,
   `enable_operations` dan `enable_tasks` bertanda. Untuk `enable_staff_onboarding`,
   kekalkan pilihan yang digunakan pada deploy terakhir.
7. Uji dengan data rekaan: cipta → kemajuan → hantar → kembalikan → hantar → sahkan.

## Undur
Deploy semula tanpa `enable_tasks`; menu kembali kepada "Akan datang". Table dan
rekod boleh dibiarkan. Jangan padam table yang sudah mengandungi rekod.
