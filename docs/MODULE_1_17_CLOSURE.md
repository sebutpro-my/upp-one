
# MODULE 1.17 — PWA OPTIMIZATION

## 1. Maklumat Modul

- Projek: UPP ONE
- Master Roadmap: V2.0
- Fasa: 1 — Foundation
- Modul: 1.17 — PWA Optimization
- Tarikh penutupan: 15 Disember 2026
- Status: LULUS DALAM SKOP PEMBANGUNAN

## 2. Objektif

Mengoptimumkan Progressive Web App UPP ONE
meliputi konfigurasi, pemasangan, pengurusan
cache, pengesanan versi, kemas kini aplikasi,
pengendalian sambungan internet, prestasi
dan regresi keselamatan.

## 3. Status Submodul

| Submodul | Status |
|---|---|
| 1.17A — PWA Configuration Audit | LULUS |
| 1.17B — Manifest, Icons & Installability | LULUS |
| 1.17C — Cache & Application Update Strategy | LULUS |
| 1.17D — Connectivity & Offline Handling | LULUS |
| 1.17E — Essential Performance Review | LULUS |
| 1.17F — Critical PWA & Security Regression | LULUS |
| 1.17G — Module Closure | SELESAI SELEPAS COMMIT |

## 4. Pencapaian

- PWA manifest identity dan metadata ditambah baik.
- Enam aset ikon disahkan dari segi kewujudan,
  format dan dimensi.
- Pemasangan PWA iPhone disahkan.
- Mekanisme service worker Flutter diaudit.
- Polisi cache aplikasi dimuktamadkan.
- Identiti unik setiap build diimplementasikan.
- Deployment metadata dijana melalui GitHub Actions.
- Application Version Tracking diimplementasikan.
- Application Update Gate diintegrasikan.
- Semakan versi berkala setiap lima minit.
- Notifikasi kemas kini aplikasi berfungsi.
- Pilihan Kemudian dan Kemas Kini disediakan.
- Build Asset Versioning diimplementasikan.
- Pemuatan build terkini disahkan melalui ujian live.
- Pengendalian kehilangan dan pemulihan internet
  disahkan dalam skop pengujian.
- Prestasi penggunaan aplikasi dinilai memuaskan.
- Regresi PWA iPhone dan keselamatan asas disahkan.

## 5. Rekod Pengujian

Keputusan berikut berdasarkan pengesahan
workflow dan pengujian oleh pemilik projek.

| Kategori | Keputusan |
|---|---|
| Icon Structure Verification | 6/6 |
| Icon Dimension Verification | 6/6 |
| iPhone Installability | 10/10 |
| Deployment Cache Audit | 7/7 |
| Version Metadata Inspection | 1/1 |
| Service Worker Inspection | 1/1 |
| Browser Cache Audit | 9/9 |
| Deployment Metadata CI Validation | 9/9 |
| Live Deployment Metadata Verification | 7/7 |
| Application Build Identity Tests | 18/18 |
| Consolidated Version Tracking Tests | 12/12 |
| Update Runtime Verification | 8/8 |
| Final Live Update Verification | 6/6 |
| Connectivity & Offline Testing | 5/5 |
| Essential Performance Review | 4/4 |
| Critical PWA & Security Regression | 6/6 |
| JUMLAH PENGESAHAN | 115/115 |

Jumlah tersebut merangkumi pemeriksaan konfigurasi,
ujian automatik, pengesahan manual dan penilaian
pengalaman pengguna.

Ia bukan jumlah unit test sahaja.

## 6. Safe Cache Strategy

Kesemua 12 polisi telah diluluskan.

- CP-01: Static Asset Caching.
- CP-02: No Custom Service Worker.
- CP-03: No Sensitive Data Cache.
- CP-04: No Offline Authentication Bypass.
- CP-05: No Offline Transaction Queue.
- CP-06: Controlled Hosting HTTP Cache.
- CP-07: Deployment Identification.
- CP-08: Network-based Update Detection.
- CP-09: Controlled Application Reload.
- CP-10: Cross-App Cache Isolation.
- CP-11: Existing Session Security.
- CP-12: No Additional Infrastructure Cost.

## 7. Komponen Baharu

- lib/core/models/app_build_identity.dart
- lib/core/services/remote_version_metadata_service.dart
- lib/core/services/remote_version_http_transport.dart
- lib/core/services/app_version_comparison_service.dart
- lib/core/services/app_update_reload_web.dart
- lib/core/services/app_update_reload_stub.dart
- lib/widgets/app_update_gate.dart
- test/app_build_identity_test.dart
- test/app_version_tracking_test.dart

## 8. Komponen Dikemas Kini

- web/manifest.json
- .github/workflows/deploy-web.yml
- lib/main.dart

Fail deployment.json dijana semasa build
dan tidak memerlukan penyimpanan dalam database.

## 9. Pembetulan Teknikal

### Analyzer Correction

Isu Dart Analyzer telah diperbetulkan.
Workflow disahkan hijau.

### URL Compatibility

Parameter utm_source dibenarkan dalam
pengesahan URL kemas kini tanpa membuka
akses kepada parameter authentication
atau recovery yang tidak dibenarkan.

### Update Runtime Correction

Semakan berkala dikurangkan kepada lima minit.
Diagnostik runtime ditambah.
Struktur Navigator dikekalkan semasa
paparan banner kemas kini.

### Build Asset Versioning

URL flutter_bootstrap.js dan main.dart.js
menggunakan identiti build untuk mengurangkan
risiko pemuatan JavaScript lama.

Keberkesanan pembetulan disahkan melalui
ujian kemas kini aplikasi live.

## 10. Keselamatan

- Tiada perubahan SQL.
- Tiada perubahan RLS.
- Tiada perubahan pemetaan permission.
- Tiada perubahan konfigurasi authentication.
- Tiada custom service worker baharu.
- Tiada offline transaction queue baharu.
- Tiada pemadaman cache aplikasi lain.
- Tiada pemadaman token secara sengaja
  oleh mekanisme kemas kini.
- Tiada automatic reload oleh AppUpdateGate.
- Tiada perubahan release gates.

Public registration kekal OFF.
Pilot kekal disarmed.
Account mutations kekal disabled.

Semua kawalan keselamatan terdahulu
kekal terpakai.

## 11. Batasan dan Release Gates

- Tujuh ujian pemasangan standalone Safari
  MacBook tidak dapat dijalankan kerana
  batasan macOS Big Sur.

- Pemasangan dan paparan ikon maskable
  pada Android belum disahkan.

- Pemeriksaan langsung Cache Storage iPhone
  dan pengesahan teknikal bahawa data sensitif
  tidak disimpan dalam cache masih tertunggak.

- Penilaian prestasi berdasarkan pengalaman
  pengguna, bukan benchmark teknikal formal.

- Pengujian semasa bukan audit keselamatan bebas.

- Semua release gates terdahulu kekal terpakai.

- Pengesahan keserasian peranti yang disokong,
  kelulusan ICT dan keselamatan data perlu
  diselesaikan sebelum penggunaan rasmi.

- Data operasi sebenar tidak dibenarkan
  sehingga kelulusan dan kawalan berkaitan
  disahkan.

## 12. Kos Pembangunan

Kos infrastruktur tambahan: RM0.

Tiada dependency baharu ditambah.
Tiada perubahan pelan hosting.
Tiada perubahan pelan Supabase.

## 13. Pendekatan Pembangunan

Smart Development Protocol V1.1 dikekalkan.

Pembangunan seterusnya hendaklah:

- Mengutamakan fungsi yang benar-benar diperlukan.
- Menggabungkan langkah berkaitan apabila selamat.
- Mengelakkan pengujian bertindih.
- Menggunakan semula ujian regresi sedia ada.
- Mengelakkan perubahan kod tanpa keperluan.
- Menyediakan kod penuh bagi penggantian fail panjang.
- Mengekalkan keselamatan dan release gates.
- Mengekalkan skop Master Roadmap V2.0.

## 14. Keputusan Penutupan

Modul 1.17 selesai dalam skop pembangunan.

Tiada isu fungsi tertunggak dilaporkan
dalam pengujian live yang dilaksanakan.

Batasan pengujian dan release gates
hendaklah dikekalkan dalam rekod projek.

## 15. Modul Seterusnya

1.18 — Final Foundation Regression.

Selepas Modul 1.18 ditutup, pembangunan
diteruskan kepada:

FASA 2 — PENGURUSAN SURAT-MENYURAT.

Tiada perubahan skop Master Roadmap V2.0.
