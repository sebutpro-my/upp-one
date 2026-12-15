UPP ONE — MASTER ROADMAP V2.0
MAKLUMAT DOKUMEN
Nama sistem: UPP ONE
Versi roadmap: 2.0
Tarikh kemas kini checkpoint: 15 Disember 2026
Tarikh kelulusan skop: 30 November 2026
Status: Dalam pembangunan
Pemilik projek: Unit Pembangunan dan Penyelenggaraan
Jabatan: Jabatan Agama Islam Negeri Johor
Sasaran kos pembangunan awal: RM0
Slogan:
Satu Sistem. Satu Pusat Data. Satu Pengurusan.
KETETAPAN PINDAAN V2.0
Master Roadmap V2.0 menggantikan ketetapan
skop dalam roadmap versi terdahulu.
UPP ONE merupakan sistem pengurusan
bersepadu khusus untuk pentadbiran dan
pengurusan dalaman kakitangan UPP.
Sistem Pengurusan Sekolah Agama Johor
diasingkan daripada skop pembangunan
utama UPP ONE dan akan dipertimbangkan
sebagai projek berasingan pada masa hadapan.
Pembangunan sistem sekolah tidak menjadi
prasyarat kepada penyiapan UPP ONE.
Tiada perubahan kepada komponen aplikasi
yang telah dibangunkan dan disahkan lulus.
---
OBJEKTIF SISTEM
Memusatkan pengurusan pentadbiran UPP.
Mendigitalkan rekod surat-menyurat.
Memudahkan pengurusan dokumen dan fail.
Memantau tugasan kakitangan.
Memantau projek dan kontrak.
Memantau peruntukan dan kewangan.
Merekod aktiviti unit.
Merekod aduan dan permohonan baik pulih.
Memudahkan penyediaan laporan pengurusan.
Mengurangkan pengulangan kemasukan data.
Meningkatkan kebolehkesanan rekod.
Menyediakan kawalan akses mengikut peranan.
---
SKOP PENGGUNA
Pengguna awal terdiri daripada 16 kakitangan
UPP yang diberi kebenaran.
Jawatan	Bilangan
Penolong Pengarah Pembangunan	1
Jurutera	0
Penolong Jurutera	9
Pembantu Teknikal/Kemahiran	0
Kerani/Pembantu Tadbir	3
Penghantar Surat/Pembantu Am	2
Pembantu Kewangan	1
Jumlah	16
Struktur peranan turut menyediakan ruang
untuk jawatan yang belum diisi.
Tiada pendaftaran akaun terbuka kepada
orang awam.
Akaun pihak sekolah, PPID dan Bahagian
Pendidikan Islam tidak termasuk dalam
skop pembangunan semasa.
---
TEKNOLOGI PEMBANGUNAN
Flutter Web.
Progressive Web App (PWA).
GitHub Repository.
GitHub Actions.
GitHub Pages.
Supabase Database (digunakan dalam pembangunan).
Supabase Authentication (digunakan dalam pembangunan).
Row Level Security (dilaksanakan dalam skop akaun dan akses semasa).
Google Drive/OneDrive melalui pautan
dokumen dengan kawalan akses (dirancang).
Pembangunan mengutamakan penggunaan
perkhidmatan percuma dalam had kuota
yang dibenarkan.
Penggunaan infrastruktur sebenar kerajaan
tertakluk kepada kelulusan dan semakan ICT.
---
MASTER ROADMAP V2.0
Fasa	Skop	Status
0	Perancangan dan seni bina	Selesai
1	Asas sistem, akaun dan dashboard	Dalam pembangunan
2	Pengurusan surat-menyurat	Belum mula
3	Pengurusan dokumen dan fail	Belum mula
4	Pengurusan tugasan kakitangan	Belum mula
5	Pengurusan projek dan kontrak	Belum mula
6	Pengurusan peruntukan dan kewangan	Belum mula
7	Pengurusan aktiviti unit	Belum mula
8	Dashboard analitik dan laporan	Belum mula
9	Integrasi dan keselamatan sistem	Belum mula
10	Pelaksanaan rintis dalaman UPP	Belum mula
11	Pelaksanaan rasmi UPP ONE	Belum mula
---
FASA 0 — PERANCANGAN DAN SENI BINA
Status: SELESAI
[x] 0.1 Penetapan objektif sistem
[x] 0.2 Nama dan identiti sistem
[x] 0.3 Penentuan skop pembangunan
[x] 0.4 Struktur organisasi dan pengguna
[x] 0.5 Polisi pengurusan arkib
[x] 0.6 Tahap akses pengguna
[x] 0.7 Pemilihan teknologi
[x] 0.8 Infrastruktur pembangunan
[x] 0.9 Akaun pembangunan
[x] 0.10 Repositori GitHub
[x] 0.11 Konfigurasi deployment
Skop Fasa 0 tertakluk kepada pindaan
Master Roadmap V2.0.
FASA 1 — ASAS SISTEM DAN DASHBOARD
Status: SELESAI DALAM SKOP PEMBANGUNAN — 15 Disember 2026 (selepas commit penutupan). Bukan kelulusan pilot atau penggunaan rasmi.
1.1 Identiti visual dan PWA
[x] Aset logo rasmi
[x] Logo utama
[x] Logo horizontal
[x] Logo monogram
[x] Logo Light/Dark Mode
[x] Favicon
[x] PWA manifest
[x] Pengujian aset logo
1.2 UPP ONE Design System
[x] 1.2A Sistem warna berpusat
[x] 1.2B Font dan tipografi
[x] 1.2C Konfigurasi tema
[x] 1.2D Komponen logo
[x] 1.2E Komponen butang dan kad
[x] 1.2F Komponen borang
[x] 1.2G Komponen status dan notifikasi
[x] 1.2H Penyimpanan pilihan tema
[x] 1.2I Halaman khas Design System
[x] 1.2J Ujian regresi akhir
1.2G Status dan notifikasi
[x] 1.2G-1 AppStatusBadge
[x] 1.2G-2 AppPriorityBadge
[x] 1.2G-3 AppAlert
[x] 1.2G-4 AppNotificationCard
[x] 1.2G-5 AppEmptyState
[x] 1.2G-6 AppLoadingState
[x] 1.2G-7 AppErrorState
[x] 1.2G-8A Pembinaan StatusPreview
[x] 1.2G-8B Integrasi StatusPreview
[x] 1.2G-9A Ujian Light Mode
[x] 1.2G-9B Ujian Dark Mode
[x] 1.2G-10A Ujian Badge
[x] 1.2G-10B Ujian AppAlert
[x] 1.2G-10C Ujian AppNotificationCard
[x] 1.2G-10D Ujian AppEmptyState
[x] 1.2G-10E Ujian AppLoadingState
[x] 1.2G-10F Ujian AppErrorState
[x] 1.2G-10G Ujian integrasi StatusPreview
1.2H Penyimpanan pilihan tema
[x] Mekanisme penyimpanan tema
[x] Penyimpanan Light Mode
[x] Penyimpanan Dark Mode
[x] Pengesahan selepas refresh
[x] Pengesahan selepas aplikasi ditutup
[x] Ujian automatik
1.2I Halaman Design System
[x] Halaman khas Design System
[x] Pengujian logo
[x] Warna dan tipografi
[x] Komponen butang dan kad
[x] Komponen borang
[x] Komponen status dan notifikasi
[x] Navigasi kategori komponen
[x] Ujian responsif
1.2J Ujian akhir Design System
[x] Pengujian keseluruhan komponen
[x] Pengujian Light/Dark Mode
[x] Pengujian kebolehcapaian
[x] Pengujian responsif
[x] Ujian regresi keseluruhan
1.3 Splash Screen dan Log Masuk
[x] 1.3.1 Splash screen rasmi
[x] 1.3.2 Animasi pembukaan
[x] 1.3.3 Halaman log masuk
[x] 1.3.4 Input e-mel dan kata laluan
[x] 1.3.5 Papar/sembunyi kata laluan
[x] 1.3.6 Pengesahan input
[x] 1.3.7 Lupa kata laluan
[x] 1.3.8 Loading dan ralat
[x] 1.3.9 Ujian responsif
[x] 1.3.10 Ujian regresi
1.4 Authentication dan Supabase
[x] 1.4.1 Penyediaan Supabase
[x] 1.4.2 Konfigurasi pangkalan data
[x] 1.4.3 Integrasi Flutter dan Supabase
[x] 1.4.4 Pengesahan pengguna
[x] 1.4.5 Session management
[x] 1.4.6 Log masuk dan log keluar
[x] 1.4.7 Tetapan semula kata laluan
[x] 1.4.8 Kawalan halaman
[x] 1.4.9 Row Level Security
[x] 1.4.10 Ujian keselamatan (skop pembangunan)
1.5 Pengurusan Akaun dan Peranan
Status: SELESAI DALAM SKOP PEMBANGUNAN — 11 Disember 2026.
Pendaftaran biasa kakitangan kekal dikunci; penutupan ini bukan kelulusan penggunaan rasmi. Pengujian staging dan release gates masih tertunggak.
Rujukan: MODULE_1_5_CLOSURE.md.
[x] 1.5.1 Pangkalan data profil
[x] 1.5.2 Peranan pengguna
[x] 1.5.3 Hierarki organisasi
[x] 1.5.4 Pendaftaran oleh pentadbir (Pilot R2/R3; pendaftaran biasa masih dikunci)
[x] 1.5.5 Pengaktifan akaun
[x] 1.5.6 Kebenaran mengikut peranan
[x] 1.5.7 Pertukaran jawatan
[x] 1.5.8 Kawalan akses pentadbir
[x] 1.5.9 Rekod aktiviti akaun
[x] 1.5.10 Ujian akses pengguna (skop semasa; ujian staging tertunggak)
1.6 Profil kakitangan
Status: SELESAI DALAM SKOP PEMBANGUNAN — 11 Disember 2026.
[x] 1.6A Semakan seni bina
[x] 1.6B Paparan Profil Saya
[x] 1.6C Pengemaskinian profil sendiri secara terkawal
[x] 1.6D Ujian regresi dan penutupan
Rujukan: MODULE_1_6_CLOSURE.md.
1.7 Navigasi utama
Status: SELESAI DALAM SKOP PEMBANGUNAN — 12 Disember 2026.
[x] 1.7A Seni bina dan pemetaan permission
[x] 1.7B Application Shell dan sidebar
[x] 1.7C Header dan menu pengguna
[x] 1.7D Navigasi mudah alih
[x] 1.7E Integrasi AccessGuard dan permission
[x] 1.7F Identiti pengguna
[x] 1.7G Ujian regresi dan penutupan dokumentasi (disahkan pemilik projek)
Rujukan: MODULE_1_7_CLOSURE.md.
1.8 Dashboard Ketua Unit
Status: SELESAI DALAM SKOP PEMBANGUNAN — 12 Disember 2026.
[x] 1.8A Seni bina dan kontrak data
[x] 1.8B Paparan dashboard dan penggunaan semula komponen
[x] 1.8C Integrasi peranan dan pengujian langsung
[x] 1.8D Regresi akhir (penutupan dokumentasi tertakluk kepada commit)
Rujukan: MODULE_1_8_CLOSURE.md.
1.9 Dashboard kakitangan teknikal
Status: SELESAI DALAM SKOP PEMBANGUNAN — 13 Disember 2026.
[x] 1.9A Paparan dashboard dan pemetaan permission
[x] 1.9B Integrasi mengikut peranan
[x] 1.9C Pengujian fungsi dan regresi (penutupan dokumentasi tertakluk kepada commit)
Rujukan: MODULE_1_9_CLOSURE.md.
1.10 Dashboard Pembantu Tadbir
Status: SELESAI DALAM SKOP PEMBANGUNAN — 13 Disember 2026.
[x] 1.10A Paparan dashboard dan pemetaan permission
[x] 1.10B Integrasi mengikut peranan
[x] 1.10C Pengujian fungsi, pemulihan peranan dan regresi (penutupan dokumentasi tertakluk kepada commit)
Rujukan: MODULE_1_10_CLOSURE.md.
1.11 Dashboard Penghantar Surat
Status: SELESAI DALAM SKOP PEMBANGUNAN — 13 Disember 2026.
[x] 1.11A Paparan dashboard dan pemetaan permission
[x] 1.11B Integrasi mengikut peranan
[x] 1.11C Pengujian fungsi, pemulihan peranan dan regresi (penutupan dokumentasi tertakluk kepada commit)
Rujukan: MODULE_1_11_CLOSURE.md.
1.12 Dashboard Pembantu Kewangan
Status: SELESAI DALAM SKOP PEMBANGUNAN — 13 Disember 2026.
[x] 1.12A Paparan dashboard dan pemetaan permission, termasuk asas Inden dan EFT
[x] 1.12B Integrasi mengikut peranan
[x] 1.12C Pengujian fungsi, pemulihan peranan dan regresi (penutupan dokumentasi tertakluk kepada commit)
Rujukan: MODULE_1_12_CLOSURE.md.
1.13 Dashboard Pentadbir Sistem
Status: SELESAI DALAM SKOP PEMBANGUNAN — 13 Disember 2026.
[x] 1.13A Paparan dashboard dan pemetaan permission
[x] 1.13B Integrasi mengikut peranan
[x] 1.13C Pengujian fungsi dan regresi (penutupan dokumentasi tertakluk kepada commit)
Rujukan: MODULE_1_13_CLOSURE.md.
1.14 Pusat notifikasi
Status: SELESAI DALAM SKOP PEMBANGUNAN — 14 Disember 2026 (penutupan dokumentasi tertakluk kepada commit).
[x] 1.14A Seni bina dan polisi keselamatan
[x] 1.14B Database, RLS dan Secure RPC
[x] 1.14C Model dan service
[x] 1.14D Notification Centre UI
[x] 1.14E Integrasi header dan navigasi
[x] 1.14F Pengujian langsung, regresi keselamatan dan pembersihan
[x] 1.14G-1 Pengarkiban dua migration (workflow dilaporkan hijau)
[x] 1.14G-2/G-3 Dokumentasi penutupan dan kemas kini roadmap (tertakluk kepada commit)
Rujukan: MODULE_1_14_CLOSURE.md.
Termasuk paparan notifikasi dalam aplikasi bagi status penghantaran surat kepada penerima yang dibenarkan; pencetus sebenar di Fasa 2.
Termasuk notifikasi Inden Kerja dan EFT tersedia kepada PIC projek; pencetus sebenar di Fasa 6.
1.15 hingga 1.18
[x] 1.15 Tetapan aplikasi — penutupan teknikal
[x] 1.15A–1.15D Pelaksanaan (workflow hijau)
[x] 1.15E Pengujian fungsi, tema, sesi dan integriti akses
[x] 1.15F Dokumentasi penutupan dan kemas kini roadmap (tertakluk kepada commit roadmap)
Rujukan: MODULE_1_15_CLOSURE.md.
[x] 1.16 Paparan responsif — penutupan teknikal
[x] 1.16A–1.16D Seni bina, navigasi, dashboard dan halaman responsif
[x] 1.16E Regresi responsif dan keselamatan
[x] 1.16F Dokumentasi penutupan dan kemas kini roadmap (tertakluk kepada commit roadmap)
Rujukan: MODULE_1_16_CLOSURE.md.
[x] 1.17 Pengoptimuman PWA — selesai dalam skop pembangunan
[x] 1.17A–1.17F Konfigurasi, pemasangan, cache, kemas kini, connectivity, prestasi dan regresi kritikal
[x] 1.17G Dokumentasi penutupan dan kemas kini roadmap (workflow dilaporkan hijau)
Rujukan: MODULE_1_17_CLOSURE.md.
[x] 1.18 Ujian regresi Fasa 1 — selesai dalam skop pembangunan selepas commit penutupan
[x] 1.18A Final Integration Verification — 8/8 lulus
[x] 1.18B Release Gates & Readiness Review — keputusan diluluskan pemilik projek
[x] 1.18C Foundation Closure & Roadmap Update — tertakluk kepada commit penutupan
Rujukan: MODULE_1_18_CLOSURE.md.
FASA 2 — PENGURUSAN SURAT-MENYURAT
Status: SETERUSNYA — belum mula; data simulasi sahaja.
[ ] 2.1 Pangkalan data surat
[ ] 2.2 Pendaftaran surat masuk
[ ] 2.3 Semakan dan minit Ketua Unit
[ ] 2.4 Penetapan PIC
[ ] 2.5 Notifikasi surat masuk
[ ] 2.6 Pengesahan bacaan surat
[ ] 2.7 Pemantauan tindakan surat
[ ] 2.8 Pendaftaran surat keluar
Rekod pegawai penyedia surat dan PIC bertanggungjawab secara berasingan; kedua-duanya boleh merupakan orang yang sama.
[ ] 2.9 Semakan dan rekod tandatangan
[ ] 2.10 Rekod penghantaran surat
Rekod penghantar ditugaskan, status, tarikh/masa, penerima, bukti penerimaan jika berkenaan, catatan dan sebab kegagalan/kelewatan.
Selepas pengesahan status berjaya, gagal, tertangguh atau penghantaran semula berjaya disimpan, backend menjana notifikasi dalam aplikasi kepada Pembantu Tadbir yang berkenaan, penyedia surat dan PIC yang dibenarkan. Tiada notifikasi untuk status menunggu atau dalam penghantaran.
Hadkan akses kepada rekod ditugaskan dan medan penghantaran yang dibenarkan. Penerima ditentukan oleh backend, bukan pilihan bebas penghantar. Nyahpendua penerima dan cegah notifikasi berganda bagi peristiwa yang sama; semak akses ketika membuka butiran dan bukti. Push notification ditangguhkan. Keperluan ini dipersetujui pemilik projek pada Modul 1.11.
[ ] 2.11 Hubungan surat dan jawapan
[ ] 2.12 Folder surat kakitangan
[ ] 2.13 Import nombor fail sedia ada
[ ] 2.14 Carian dan penapisan
[ ] 2.15 Pengurusan arkib
[ ] 2.16 Statistik surat-menyurat
[ ] 2.17 Rekod audit
[ ] 2.18 Ujian keseluruhan modul
FASA 3 — PENGURUSAN DOKUMEN DAN FAIL
Status: BELUM MULA
[ ] 3.1 Pangkalan data dokumen
[ ] 3.2 Kategori fail
[ ] 3.3 Pendaftaran nombor fail
[ ] 3.4 Hubungan dokumen dengan surat
[ ] 3.5 Hubungan dokumen dengan projek
[ ] 3.6 Pautan Google Drive/OneDrive
Inden dan EFT memerlukan penyimpanan dokumen terhad, pengesahan identiti serta kawalan akses muat turun; tiada pautan awam. Kaedah penyimpanan tertakluk kepada kelulusan dan pengesahan keselamatan.
[ ] 3.7 Folder mengikut kategori
[ ] 3.8 Dokumen mengikut daerah
[ ] 3.9 Dokumen mengikut institusi
[ ] 3.10 Pengurusan versi dokumen
[ ] 3.11 Carian dokumen
[ ] 3.12 Kawalan akses
[ ] 3.13 Arkib dokumen
[ ] 3.14 Rekod audit
[ ] 3.15 Ujian keseluruhan modul
FASA 4 — PENGURUSAN TUGASAN
Status: BELUM MULA
[ ] 4.1 Pangkalan data tugasan
[ ] 4.2 Penciptaan tugasan
[ ] 4.3 Penetapan PIC
[ ] 4.4 Tarikh mula dan akhir
[ ] 4.5 Tahap keutamaan
[ ] 4.6 Tugasan daripada surat
[ ] 4.7 Tugasan daripada arahan
[ ] 4.8 Tugasan berkaitan projek
[ ] 4.9 Kemas kini kemajuan
[ ] 4.10 Catatan dan maklum balas
[ ] 4.11 Peringatan tugasan
[ ] 4.12 Pengesanan tugasan lewat
[ ] 4.13 Pengesahan penyelesaian
[ ] 4.14 Kalendar dan Kanban
[ ] 4.15 Statistik beban kerja
[ ] 4.16 Ujian keseluruhan modul
FASA 5 — PENGURUSAN PROJEK DAN KONTRAK
Status: BELUM MULA
5A Pendaftaran dan perancangan
[ ] 5.1 Pangkalan data projek
[ ] 5.2 Pendaftaran projek
[ ] 5.3 Kategori projek
[ ] 5.4 Lokasi dan daerah
[ ] 5.5 Bangunan atau institusi
[ ] 5.6 Tahun projek
[ ] 5.7 Skop dan objektif
[ ] 5.8 Anggaran kos
[ ] 5.9 Sumber peruntukan
[ ] 5.10 Penetapan PIC
5B Perolehan dan kontrak
[ ] 5.11 Kaedah perolehan
[ ] 5.12 Rekod kontraktor
[ ] 5.13 Pendaftaran kontraktor
[ ] 5.14 Rekod sebut harga/tender
[ ] 5.15 Pelantikan kontraktor
[ ] 5.16 Surat Setuju Terima
[ ] 5.17 Inden Kerajaan/Inden Kerja
Pantau dokumen kontraktor selepas SST (insurans kerja, akuan sumpah, penyata bank dan dokumen berkaitan), penerimaan, semakan kelengkapan dan status inden. Pendaftaran inden rasmi dan notifikasi PIC di Fasa 6.
[ ] 5.18 Harga kontrak
[ ] 5.19 Tempoh kontrak
[ ] 5.20 Penyerahan tapak
5C Pemantauan projek
[ ] 5.21 Jadual pelaksanaan
[ ] 5.22 Kemajuan fizikal
[ ] 5.23 Kemajuan kewangan
[ ] 5.24 Pemeriksaan tapak
[ ] 5.25 Laporan tapak
[ ] 5.26 Gambar kemajuan
[ ] 5.27 Arahan tapak
[ ] 5.28 Isu dan risiko
[ ] 5.29 APK/VO
[ ] 5.30 Lanjutan Masa (EOT)
[ ] 5.31 Pemantauan kelewatan
[ ] 5.32 Rekod LAD
5D Penyiapan dan penutupan
[ ] 5.33 Pemeriksaan akhir
[ ] 5.34 Perakuan Siap Kerja
[ ] 5.35 Perakuan Bayaran/Muktamad
[ ] 5.36 Kos muktamad
[ ] 5.37 Tempoh tanggungan kecacatan
[ ] 5.38 Aduan kecacatan
[ ] 5.39 Pengesahan pembaikan
[ ] 5.40 Sasaran dan outcome
[ ] 5.41 Penutupan projek
[ ] 5.42 Arkib sejarah projek
[ ] 5.43 Laporan projek
[ ] 5.44 Ujian keseluruhan modul
5E Aduan dan baik pulih dalaman
Pecahan kerja bagi skop dalaman yang
dikekalkan dalam Master Roadmap V2.0.
[ ] Rekod aduan diterima
[ ] Rekod permohonan baik pulih
[ ] Saluran penerimaan aduan
[ ] Kategori kerosakan
[ ] Maklumat asas lokasi
[ ] Tahap keutamaan
[ ] Penetapan PIC
[ ] Pemeriksaan tapak
[ ] Penilaian teknikal
[ ] Anggaran kos pembaikan
[ ] Pemantauan tindakan
[ ] Penukaran kepada rekod projek
[ ] Pengesahan kerja selesai
[ ] Sejarah pembaikan
[ ] Ujian keseluruhan
Semua rekod dimasukkan dan diuruskan
oleh kakitangan UPP sahaja.
Tiada portal permohonan terus daripada
pihak sekolah dalam skop semasa.
Cadangan pengembangan memo projek
Memo SST dan Inden Kerajaan.
Memo Perakuan Siap dan Bayaran/Muktamad.
Memo APK.
Memo EOT.
Memo surat-menyurat.
Pelaksanaan penjanaan memo automatik
tertakluk kepada persetujuan skop terperinci.
FASA 6 — PERUNTUKAN DAN KEWANGAN
Status: BELUM MULA
[ ] 6.1 Pangkalan data peruntukan
[ ] 6.2 Peruntukan tahunan
[ ] 6.3 Sumber peruntukan
[ ] 6.4 Agihan mengikut daerah
[ ] 6.5 Agihan mengikut projek
[ ] 6.6 Komitmen kewangan
[ ] 6.7 Rekod harga kontrak
[ ] 6.8 Implikasi kewangan APK
[ ] 6.9 Tuntutan kontraktor
[ ] 6.10 Bayaran kemajuan
[ ] 6.11 Bayaran muktamad
[ ] 6.12 Baki peruntukan
[ ] 6.13 Pemantauan perbelanjaan
[ ] 6.14 Amaran peruntukan
[ ] 6.15 Pindaan peruntukan
[ ] 6.16 Laporan kewangan
[ ] 6.17 Eksport laporan
[ ] 6.18 Ujian keseluruhan modul
Keperluan tambahan Modul 1.12 (dipersetujui pemilik projek):
[ ] Pendaftaran Inden Kerja rasmi: projek, nombor, tarikh, nilai, kontraktor, dokumen dan PIC daripada rekod projek; peringatan inden belum tersedia selepas dokumen lengkap.
[ ] Rekod EFT bagi setiap bayaran kemajuan atau muktamad: rujukan, tarikh, amaun, rekod bayaran berkaitan dan dokumen rasmi. Sokong beberapa bayaran dan sejarah versi tanpa menimpa rekod terdahulu atau mengira bayaran dua kali. Status bayaran dilepaskan mesti disahkan daripada sumber rasmi, bukan sekadar muat naik EFT.
[ ] Notifikasi dalam aplikasi kepada PIC selepas rekod Inden/EFT dan dokumen sah tersedia; penerima ditentukan backend, nyahpendua peristiwa dan penerima. Status bacaan PIC berasingan daripada status rasmi inden atau bayaran.
[ ] Panel Dokumen & Bayaran Projek Saya untuk PIC: semak dan muat turun Inden/EFT projek ditugaskan; serahan EFT kepada kontraktor oleh PIC melalui saluran dibenarkan. Tiada akaun kontraktor dalam skop semasa.
[ ] Kawalan akses backend bagi kewangan, PIC dan Ketua Unit mengikut skop diluluskan; audit muat naik, pindaan, penggantian dan muat turun. Uji akses silang projek dan kegagalan notifikasi sebelum pelepasan.
[ ] Bezakan baki selepas bayaran, baki komitmen dan peruntukan belum dikomitmen; formula dimuktamadkan mengikut rekod rasmi, pelarasan dan APK. Kod peruntukan tidak di-hardcode.
Penjanaan Inden dan EFT serta pembayaran kekal melalui sistem rasmi sedia ada; UPP ONE hanya merekod, memantau dan menyediakan akses terkawal.
Modul ini merupakan sistem pemantauan
dalaman dan bukan pengganti sistem
perakaunan rasmi kerajaan.
FASA 7 — PENGURUSAN AKTIVITI UNIT
Status: BELUM MULA
[ ] 7.1 Kalendar aktiviti
[ ] 7.2 Pendaftaran mesyuarat
[ ] 7.3 Lawatan tapak
[ ] 7.4 Program dan lawatan rasmi
[ ] 7.5 Jadual pemeriksaan
[ ] 7.6 Kakitangan terlibat
[ ] 7.7 Notifikasi dan peringatan
[ ] 7.8 Rekod kehadiran
[ ] 7.9 Catatan dan minit mesyuarat
[ ] 7.10 Tindakan susulan
[ ] 7.11 Sejarah aktiviti
[ ] 7.12 Laporan aktiviti
[ ] 7.13 Ujian keseluruhan modul
FASA 8 — ANALITIK DAN LAPORAN
Status: BELUM MULA
[ ] 8.1 Integrasi data semua modul
[ ] 8.2 Statistik surat
[ ] 8.3 Statistik tindakan surat
[ ] 8.4 Statistik tugasan
[ ] 8.5 Statistik projek tahunan
[ ] 8.6 Statistik projek daerah
[ ] 8.7 Kemajuan fizikal
[ ] 8.8 Kemajuan kewangan
[ ] 8.9 Pemantauan projek lewat
[ ] 8.10 Statistik aduan dalaman
[ ] 8.11 Analisis peruntukan
Termasuk laporan status Inden Kerja, EFT dan pembayaran berdasarkan rekod yang disahkan.
[ ] 8.12 Penapisan laporan
[ ] 8.13 Laporan Ketua Unit
[ ] 8.14 Laporan Dato' Pengarah
[ ] 8.15 Eksport PDF dan Excel
[ ] 8.16 Ujian ketepatan data
FASA 9 — INTEGRASI DAN KESELAMATAN
Status: BELUM MULA
[ ] 9.1 Integrasi surat dan tugasan
[ ] 9.2 Integrasi tugasan dan projek
[ ] 9.3 Integrasi projek dan kewangan
[ ] 9.4 Integrasi aduan dalaman
[ ] 9.5 Integrasi dokumen
[ ] 9.6 Integrasi notifikasi
Sahkan kawalan penerima, akses rekod dan pencegahan notifikasi berganda; kawalan asas wajib tersedia sejak Fasa 2, bukan ditangguhkan ke Fasa 9.
[ ] 9.7 Semakan polisi RLS
[ ] 9.8 Ujian akses antara peranan
[ ] 9.9 Semakan keselamatan akaun
[ ] 9.10 Perlindungan data dan dokumen
Uji akses silang projek, kawalan muat turun Inden/EFT, audit dokumen dan notifikasi PIC; kawalan asas wajib tersedia sejak modul operasi berkaitan.
[ ] 9.11 Rekod audit keseluruhan
[ ] 9.12 Backup dan pemulihan data
[ ] 9.13 Pengujian prestasi
[ ] 9.14 Semakan kuota infrastruktur
[ ] 9.15 Pengujian pelbagai peranti
[ ] 9.16 Ujian regresi menyeluruh
Keselamatan perlu dilaksanakan sejak
peringkat pembangunan awal, bukan
hanya selepas mencapai Fasa 9.
FASA 10 — PELAKSANAAN RINTIS DALAMAN
Status: BELUM MULA
[ ] 10.1 Persekitaran pengujian
[ ] 10.2 Pengujian data simulasi
[ ] 10.3 Manual pengguna
[ ] 10.4 Kelulusan penggunaan data
[ ] 10.5 Penyediaan akaun kakitangan
[ ] 10.6 Import data yang dibenarkan
[ ] 10.7 Latihan pengguna
[ ] 10.8 User Acceptance Test
[ ] 10.9 Maklum balas pengguna
[ ] 10.10 Pembetulan kelemahan
[ ] 10.11 Penilaian keberkesanan
[ ] 10.12 Laporan pelaksanaan rintis
Penggunaan data sebenar hendaklah
mendapat kebenaran yang bersesuaian.
FASA 11 — PELAKSANAAN RASMI
Status: BELUM MULA
[ ] 11.1 Kertas cadangan rasmi
[ ] 11.2 Pembentangan kepada Ketua Unit
[ ] 11.3 Pembentangan kepada Pengarah
[ ] 11.4 Semakan bersama Unit ICT
[ ] 11.5 Kelulusan penggunaan rasmi
[ ] 11.6 Pemilikan dan tadbir urus
[ ] 11.7 Penilaian hosting rasmi
[ ] 11.8 Penilaian domain rasmi
[ ] 11.9 Pelaksanaan dalam UPP
[ ] 11.10 Penyelenggaraan sistem
[ ] 11.11 Penambahbaikan berterusan
Pelaksanaan rasmi tertakluk kepada
kelulusan pihak berkuasa berkaitan.
PENGEMBANGAN MASA HADAPAN
Sistem Pengurusan Sekolah Agama Johor
Status: PROJEK BERASINGAN — DITANGGUHKAN
Skop cadangan:
Pusat data sekolah agama.
Profil lengkap sekolah.
Maklumat pentadbiran sekolah.
Maklumat tanah dan bangunan.
Inventori kemudahan.
Akaun pihak sekolah.
Akaun PPID.
Akaun Bahagian Pendidikan Islam.
Aduan kecemasan dalam talian.
Permohonan baik pulih dalam talian.
Pemantauan status permohonan.
Sejarah pembangunan sekolah.
Sejarah penyelenggaraan.
Statistik dan laporan sekolah.
Sistem ini tidak termasuk dalam
12 fasa utama pembangunan UPP ONE.
Integrasi terkawal antara kedua-dua
sistem boleh dipertimbangkan selepas
UPP ONE mencapai tahap stabil.
Seni bina, pangkalan data, API dan
mekanisme perkongsian data sistem
kedua akan ditentukan kemudian.
---
PRINSIP PEMBANGUNAN
Mengutamakan penggunaan dalaman UPP.
Menggunakan komponen yang boleh
digunakan semula.
Mengekalkan konsistensi Design System.
Mengutamakan pembangunan kos minimum.
Melaksanakan pembangunan berperingkat.
Menguji setiap perubahan.
Mengelakkan regresi fungsi sedia ada.
Melindungi data dan akses pengguna.
Mengekalkan dokumentasi pembangunan.
Mendapatkan kelulusan sebelum
perubahan skop utama.
Tidak menyimpan kata laluan, rahsia
sistem atau data rasmi kerajaan
dalam repositori awam.
Menggunakan data simulasi sehingga
kebenaran penggunaan data sebenar
dan kawalan keselamatan disahkan.
---
CHECKPOINT PEMBANGUNAN
Tarikh: 15 Disember 2026
Status berdasarkan pengesahan pengujian oleh pemilik projek.
[x] Fasa 0 selesai
[x] Modul 1.1 selesai
[x] Modul 1.2 selesai
[x] Modul 1.3 selesai dalam skop pembangunan
[x] Modul 1.4 selesai dalam skop pembangunan
[x] Modul 1.5 selesai dalam skop pembangunan
[x] Master Roadmap V2.0 diluluskan dan disimpan di GitHub
[x] Dokumentasi penutupan Modul 1.5 disimpan di GitHub
[x] Modul 1.6 — Profil kakitangan selesai dalam skop pembangunan
[x] Modul 1.7 — Navigasi utama selesai dalam skop pembangunan
[x] Modul 1.8 — Dashboard Ketua Unit selesai dalam skop pembangunan
[x] Modul 1.9 — Dashboard kakitangan teknikal selesai dalam skop pembangunan
[x] Modul 1.10 — Dashboard Pembantu Tadbir selesai dalam skop pembangunan
[x] Modul 1.11 — Dashboard Penghantar Surat selesai dalam skop pembangunan
[x] Modul 1.12 — Dashboard Pembantu Kewangan selesai dalam skop pembangunan
[x] Modul 1.13 — Dashboard Pentadbir Sistem selesai dalam skop pembangunan
[x] Modul 1.14 — Pusat Notifikasi selesai dalam skop pembangunan (commit dokumentasi tertakluk kepada pengesahan)
[x] Modul 1.15 — Tetapan Aplikasi selesai dalam skop pembangunan; fail penutupan dilaporkan workflow hijau.
[x] Modul 1.16 — Paparan Responsif selesai dalam skop pembangunan; fail penutupan dilaporkan workflow hijau.
[x] Modul 1.17 — Pengoptimuman PWA selesai dalam skop pembangunan; fail penutupan dilaporkan workflow hijau.
[x] Modul 1.18 — Ujian regresi Fasa 1 selesai dalam skop pembangunan selepas commit penutupan.
Kemajuan teknikal Fasa 1: 18/18 modul (100%) selepas commit penutupan dan roadmap.
Checkpoint seterusnya: Modul 2.1 — Pangkalan data surat.
Rekod pengujian terkini
Perkara	Keputusan
Design System — ujian automatik akhir	350/350 lulus
Design System — pengesahan regresi	20/20 lulus
Modul 1.5 — Final Transaction Integrity Audit	22/22 lulus
Modul 1.5 — Cron Execution Verification	8/8 lulus
Modul 1.5 — Final Fixture Cleanup	6/6 lulus
Modul 1.5 — Security Configuration Regression	18/18 lulus
Modul 1.5 — Final Application Regression	20/20 lulus
Modul 1.5 — Final Regression	38/38 lulus (gabungan dua baris sebelumnya)
Modul 1.6 — My Profile Page	61/61 lulus
Modul 1.6 — Secure Self-Service Profile Update	105/105 lulus
Modul 1.6 — Final Application Regression	17/17 lulus
Modul 1.6 — Live Access Revocation Protection	11/11 lulus
Modul 1.6 — Final Database Integrity	25/25 lulus (selepas pembetulan nombor telefon Test Staff)
Modul 1.6 — Jumlah pengesahan terkumpul	219/219 lulus (gabungan lima baris sebelumnya; bukan ujian automatik bebas)
Modul 1.7 — Pentadbir Sistem (iPhone)	14/14 lulus
Modul 1.7 — Test Staff (iPhone)	17/17 lulus
Modul 1.7 — Access Revocation & Recovery	12/12 lulus
Modul 1.7 — User Identity & Synchronization	16/16 lulus
Modul 1.7 — Desktop Navigation Regression	16/16 lulus
Modul 1.7 — Identity Security Regression	10/10 lulus
Modul 1.7 — Jumlah pengesahan manual	85/85 lulus (gabungan enam baris sebelumnya; dilaporkan pemilik projek)
Modul 1.8 — Live Dashboard Verification	18/18 lulus
Modul 1.8 — Test Staff Role Restoration	6/6 lulus
Modul 1.8 — Pentadbir Sistem Regression	4/4 lulus
Modul 1.8 — Jumlah pengesahan manual	28/28 lulus (gabungan tiga baris sebelumnya; dilaporkan pemilik projek)
Modul 1.9 — Technical Dashboard Verification	15/15 lulus
Modul 1.9 — Pentadbir Sistem Regression	5/5 lulus
Modul 1.9 — Jumlah pengesahan manual	20/20 lulus (gabungan dua baris sebelumnya; dilaporkan pemilik projek)
Modul 1.10 — Administration Dashboard Verification	16/16 lulus
Modul 1.10 — Role Restoration	4/4 lulus
Modul 1.10 — Admin Regression	4/4 lulus
Modul 1.10 — Jumlah pengesahan manual	24/24 lulus (gabungan tiga baris sebelumnya; dilaporkan pemilik projek)
Modul 1.11 — Operational Support Dashboard Verification	20/20 lulus
Modul 1.11 — Role Restoration	4/4 lulus
Modul 1.11 — Admin Regression	4/4 lulus
Modul 1.11 — Jumlah pengesahan manual	28/28 lulus (gabungan tiga baris sebelumnya; dilaporkan pemilik projek)
Modul 1.12 — Finance Dashboard Verification	27/27 lulus
Modul 1.12 — Role Restoration	4/4 lulus
Modul 1.12 — Admin Regression	4/4 lulus
Modul 1.12 — Jumlah pengesahan manual	35/35 lulus (gabungan tiga baris sebelumnya; dilaporkan pemilik projek)
Modul 1.13 — System Admin Dashboard Verification	20/20 lulus
Modul 1.13 — Technical Officer Regression	6/6 lulus
Modul 1.13 — Jumlah pengesahan manual	26/26 lulus (gabungan dua baris sebelumnya; dilaporkan pemilik projek)
Modul 1.8 hingga 1.13 — Jumlah pengesahan manual dashboard	161/161 lulus (jumlah terkumpul enam modul, bukan ujian regresi serentak)
Modul 1.14 — Backend dan database	231/231 pengesahan lulus
Modul 1.14 — Pengujian manual aplikasi	112/112 pengesahan lulus
Modul 1.14 — Jumlah pengesahan terkumpul	343/343 lulus (gabungan dua baris sebelumnya; termasuk semakan berulang dan hasil pembersihan, bukan ujian automatik bebas)
Modul 1.15E-1 — Live Settings Functional Testing	29/29 lulus
Modul 1.15E-2 — Theme Persistence & System Mode	24/24 lulus
Modul 1.15E-3A — Permission & Session Security	26/26 lulus
Modul 1.15 — Jumlah pengesahan manual	79/79 lulus (gabungan tiga baris sebelumnya)
Modul 1.15E-3B — Audit awal	16/21 lulus; lima perbezaan baseline diselesaikan melalui rekonsiliasi
Modul 1.15E-3B-FIX-1 — Baseline Reconciliation	6/6 lulus
Modul 1.15E-3B-FIX-2 — Release Gate Inspection	Pemeriksaan katalog dan pemetaan akses menepati baseline bagi skop diperiksa
Modul 1.15E-3B-FIX-3 — Final Registration Integrity	10/10 lulus
Modul 1.15 — Edge Function check_access	3/3 lulus; sesi sementara ditutup
Modul 1.15 — Public Registration Lock	OFF (pengesahan pemilik projek)
Modul 1.16A — Responsive Architecture	37/37 automatik lulus
Modul 1.16B — Responsive Navigation	10/10 manual lulus
Modul 1.16C — Responsive Grid	18/18 automatik lulus
Modul 1.16C — Live Dashboard	22/22 manual lulus
Modul 1.16D — Responsive Pages Baseline	21/21 manual lulus
Modul 1.16D — Multi-Screen Validation	18/18 manual lulus
Modul 1.16E — Final Live Regression	19/19 manual lulus
Modul 1.16 — Jumlah pengesahan	145/145 lulus (55 automatik + 90 manual; gabungan tujuh baris sebelumnya)
Modul 1.17 — Jumlah pengesahan	115/115 lulus (30 ujian unit, 9 semakan metadata CI dan 76 pengesahan lain; bukan jumlah ujian bebas; dilaporkan pemilik projek)
Modul 1.17 — Polisi cache	12/12 diluluskan (bukan ujian)
Modul 1.18A — Final Integration Verification	8/8 lulus (manual, dilaporkan pemilik projek)
Modul 1.18B — Release Gates & Readiness Review	Keputusan diluluskan; semua release gates kekal terbuka sehingga disahkan secara khusus.
Rekod terdahulu (30 November 2026): 177/177 ujian automatik, 37/37 ujian manual borang, 25/25 ujian status Light Mode dan 25/25 ujian status Dark Mode. Workflow pada checkpoint tersebut dilaporkan hijau dan kos pembangunan dilaporkan RM0. Angka ini ialah rekod sejarah, bukan pengesahan kos atau workflow terkini.
Kawalan pelepasan Modul 1.5
Pendaftaran biasa kakitangan kekal dikunci (`REGISTRATION\_ENABLED = false`).
Pilot kekal disarmed (`UPP\_ONE\_UI\_PILOT\_ARMED = false`).
5D-2C — Concurrent Authorization Revocation masih ditangguhkan.
Ujian kegagalan jemputan luaran, kehilangan respons HTTP, kegagalan merekod recovery, pemulihan dengan identiti Auth sah dan baki liputan authentication binding masih tertunggak.
Penemuan semakan Edge Function dan prosedur rekonsiliasi perlu ditangani sebelum pembukaan pendaftaran biasa kakitangan.
Rujuk dokumen penutupan Modul 1.5 untuk butiran dan release gates.
Penutupan modul dalam skop pembangunan tidak bermaksud semua ujian keselamatan lulus atau penggunaan rasmi diluluskan. Pendaftaran orang awam kekal di luar skop.
Kawalan pelepasan Modul 1.6
Pengemaskinian sendiri terhad kepada nama paparan dan nombor telefon.
Pengurusan avatar, perubahan e-mel log masuk, antaramuka pengurusan kata laluan, penambahbaikan kedudukan mesej konflik, perlindungan konflik versi bagi pentadbir, ujian transaksi serentak dan pengesahan migration pada pangkalan data baharu masih tertunggak.
Rujuk MODULE_1_6_CLOSURE.md. Release gates Modul 1.5 kekal terpakai.
Kawalan pelepasan Modul 1.7
Navigasi bukan pengganti penguatkuasaan akses pada server. Modul operasi belum aktif; dashboard sebenar, notifikasi, tetapan dan ujian regresi Fasa 1 kekal dalam roadmap. Ujian semua kombinasi peranan dan keadaan respons rangkaian serentak belum disahkan secara menyeluruh. Release gates Modul 1.5 dan 1.6 kekal terpakai. Rujuk MODULE_1_7_CLOSURE.md.
Kawalan pelepasan Modul 1.8
Dashboard Ketua Unit ialah asas paparan; statistik operasi belum disambungkan. Simbol — bukan nilai sifar. Aduan dan baik pulih menunggu polisi permission khusus. Penyambungan data, pilihan dashboard berbilang peranan dan liputan regresi lebih luas kekal tertunggak. Pemadatan visual telefon disasarkan dalam Modul 1.16. Polisi peranan terlindung dikekalkan; peranan sementara Test Staff dipulihkan melalui SQL pentadbiran. Release gates terdahulu kekal terpakai. Rujuk MODULE_1_8_CLOSURE.md.
Kawalan pelepasan Modul 1.9
Dashboard Kakitangan Teknikal ialah asas paparan; statistik operasi dan penguatkuasaan skop rekod mengikut PIC pada backend belum tersedia. Keutamaan dashboard unit_head, system_admin dan technical_officer digunakan tanpa pemberian permission tambahan. Regresi khusus Ketua Unit selepas integrasi 1.9, kombinasi peranan lain dan pengujian responsif menyeluruh masih tertunggak. Release gates terdahulu kekal terpakai. Rujuk MODULE_1_9_CLOSURE.md.
Kawalan pelepasan Modul 1.10
Dashboard Pembantu Tadbir ialah asas paparan; statistik dan tindakan operasi belum tersedia. Keutamaan dashboard unit_head, system_admin, technical_officer dan administration tidak menambah permission. Test Staff dipulihkan kepada technical_officer melalui Pengurusan Kakitangan berdasarkan pengesahan pemilik projek. Tiada audit pangkalan data baharu atau pengujian khusus sesi lama yang dibatalkan; regresi khusus Ketua Unit masih tertunggak. Release gates terdahulu kekal terpakai. Rujuk MODULE_1_10_CLOSURE.md.
Kawalan pelepasan Modul 1.11
Dashboard Penghantar Surat ialah asas paparan; pengesahan penghantaran, bukti dan notifikasi sebenar belum aktif. Test Staff dipulihkan kepada technical_officer melalui Pengurusan Kakitangan berdasarkan pengesahan pemilik projek. Penyeragaman permission sebenar untuk dashboard terdahulu, regresi khusus Ketua Unit, sesi lama, kombinasi peranan dan ujian responsif menyeluruh masih tertunggak. Semua release gates terdahulu kekal terpakai. Rujuk MODULE_1_11_CLOSURE.md.
Kawalan pelepasan Modul 1.12
Dashboard Pembantu Kewangan ialah asas paparan; Inden, EFT, muat naik/muat turun, notifikasi, data sebenar dan akses rekod belum aktif. Test Staff dipulihkan kepada technical_officer berdasarkan pengesahan pemilik projek. Tiada audit pangkalan data baharu; regresi sesi lama, Ketua Unit, kombinasi peranan dan penyeragaman permission terdahulu masih tertunggak. Semua release gates terdahulu kekal terpakai. Rujuk MODULE_1_12_CLOSURE.md.
Kawalan pelepasan Modul 1.13
Dashboard Pentadbir Sistem menggunakan fungsi pengurusan kakitangan dan profil sedia ada. Statistik langsung, pemantauan sesi dan keselamatan menyeluruh serta pusat audit keseluruhan belum tersedia. Tiada pertukaran peranan dalam pengujian. Penyeragaman permission dashboard terdahulu, kombinasi peranan, regresi Ketua Unit dan sesi lama, responsif menyeluruh serta release gates terdahulu kekal tertunggak. Rujuk MODULE_1_13_CLOSURE.md.
Kawalan pelepasan Modul 1.14
Asas notifikasi dalam aplikasi siap: empat RPC terhad kepada pengguna authenticated dengan semakan sesi, kelayakan dan dashboard.view; data diasingkan mengikut penerima, tanpa akses terus jadual. 31 rekod simulasi dibersihkan; tiga akaun aktif dan konfigurasi asal dikekalkan. Dua migration diarkibkan berdasarkan pengesahan pemilik projek; pemasangan bersih di staging belum diuji. Penjanaan notifikasi operasi melalui backend dipercayai, pengesahan pautan sumber dan polisi penyimpanan belum tersedia. Tiada push, e-mel, WhatsApp atau realtime dalam skop semasa. Pengujian replay token lama terhadap RPC, transaksi serentak dan pemeriksaan trafik RPC di background masih tertunggak. Semua release gates terdahulu kekal terpakai; penutupan teknikal bukan kelulusan rasmi. Rujuk MODULE_1_14_CLOSURE.md.
Kawalan pelepasan Modul 1.15
Tetapan aplikasi dan pilihan tema lulus 79/79 pengesahan manual. Audit akhir tidak mengubah struktur database atau polisi akses; baseline tiga akaun aktif, 8 roles, 56 permissions dan 154 role-permission assignments dikekalkan. settings.view dan settings.manage kekal dipetakan kepada system_admin dan unit_head sahaja. Public registration OFF; pilot disarmed; account mutations disabled; sesi pengujian sementara ditutup. Pemeriksaan katalog bukan audit keselamatan bebas. Semua release gates dan kerja tertunggak terdahulu kekal terpakai, termasuk kelulusan ICT dan regresi menyeluruh sebelum penggunaan rasmi atau data operasi sebenar. Rujuk MODULE_1_15_CLOSURE.md.
Kawalan pelepasan Modul 1.16
Seni bina responsif berpusat, Application Shell dan grid enam dashboard telah diintegrasikan. Pengesahan 145/145 dilaporkan lulus oleh pemilik projek. Pengujian visual langsung selepas integrasi terhad kepada System Admin dan Technical Officer; empat dashboard lain memerlukan pengesahan visual dalam regresi akhir atau pilot sebelum penggunaan rasmi. Tiada perubahan SQL, RLS, permission atau konfigurasi authentication dilaporkan. Pengujian bukan audit keselamatan bebas. Semua release gates terdahulu, kelulusan ICT dan sekatan data operasi sebenar kekal terpakai. Rujuk MODULE_1_16_CLOSURE.md.
Kawalan pelepasan Modul 1.17
PWA manifest, identiti build, pengesanan versi, banner kemas kini dan asset versioning telah dilaksanakan. Pengesahan 115/115 dilaporkan lulus; 12 polisi cache diluluskan. Pengujian kemas kini live Safari dan PWA iPhone serta pengujian offline asas lulus dalam skop semasa. Tujuh ujian standalone Safari MacBook tidak terpakai pada macOS Big Sur; pemasangan Android dan paparan ikon maskable belum disahkan. Pemeriksaan langsung Cache Storage iPhone dan pengesahan teknikal ketiadaan data sensitif dalam cache masih tertunggak. Penilaian prestasi bersifat pengalaman pengguna, bukan benchmark formal. Tiada perubahan SQL, RLS, pemetaan permission atau konfigurasi authentication dilaporkan. Tiada custom service worker atau offline transaction queue baharu. Semua release gates terdahulu, kelulusan ICT dan sekatan data operasi sebenar kekal terpakai. Pengujian bukan audit keselamatan bebas. Rujuk MODULE_1_17_CLOSURE.md.
Kawalan pelepasan Modul 1.18
Pengesahan integrasi akhir 8/8 dilaporkan lulus. Semakan kesediaan diluluskan pemilik projek: teruskan pembangunan menggunakan data simulasi sahaja. Semua release gates, batasan dan kerja tertunggak Modul 1.5 hingga 1.17 serta rekod terdahulu kekal terpakai tanpa pengecualian. Public registration OFF, pilot disarmed dan account mutations disabled kekal sebagai konfigurasi diluluskan; tiada audit konfigurasi langsung baharu. Penutupan teknikal bukan kelulusan pilot, penggunaan rasmi atau data operasi sebenar. Rujuk MODULE_1_18_CLOSURE.md.
Modul seterusnya
2.1 — Pangkalan data surat (Fasa 2 — Pengurusan Surat-Menyurat).
Semak struktur sedia ada, keperluan aliran kerja surat, permission, RLS dan integriti data sebelum migration. Gunakan data simulasi sahaja. Smart Development Protocol V1.1: gabungkan langkah berkaitan, gunakan semula ujian sedia ada dan fokus pada risiko sebenar. Semua release gates kekal terpakai.
---
PAUTAN PEMBANGUNAN
Repositori:
https://github.com/sebutpro-my/upp-one
GitHub Actions:
https://github.com/sebutpro-my/upp-one/actions
Aplikasi pengujian:
https://sebutpro-my.github.io/upp-one/
---
REKOD PINDAAN
Versi	Tarikh	Perubahan
1.0	November 2026	Perancangan awal UPP ONE
2.0	30 November 2026	Pengkhususan skop dalaman UPP dan pengasingan sistem sekolah agama
2.0 (checkpoint)	11 Disember 2026	Kemas kini pencapaian sehingga Modul 1.5, release gates dan checkpoint Modul 1.6; tiada pindaan skop
2.0 (checkpoint)	11 Disember 2026	Penutupan Modul 1.6 dalam skop pembangunan, 219/219 pengesahan lulus dan Modul 1.7 ditetapkan sebagai seterusnya; tiada pindaan skop
2.0 (checkpoint)	12 Disember 2026	Penutupan teknikal Modul 1.7, 85/85 pengesahan manual lulus dan Modul 1.8 ditetapkan sebagai seterusnya; tiada pindaan skop
2.0 (checkpoint)	12 Disember 2026	Penutupan teknikal Modul 1.8, 28/28 pengesahan manual lulus dan Modul 1.9 ditetapkan sebagai seterusnya; tiada pindaan skop
2.0 (checkpoint)	13 Disember 2026	Penutupan teknikal Modul 1.9, 20/20 pengesahan manual lulus dan Modul 1.10 ditetapkan sebagai seterusnya; tiada pindaan skop
2.0 (checkpoint)	13 Disember 2026	Penutupan teknikal Modul 1.10, 24/24 pengesahan manual lulus dan Modul 1.11 ditetapkan sebagai seterusnya; tiada pindaan skop
2.0 (checkpoint)	13 Disember 2026	Penutupan teknikal Modul 1.11, 28/28 pengesahan manual lulus; Modul 1.12 seterusnya; keperluan notifikasi penghantaran kepada penyedia surat dan PIC ditambah dalam skop dalaman sedia ada.
2.0 (checkpoint)	13 Disember 2026	Penutupan teknikal Modul 1.12, 35/35 pengesahan manual lulus; Modul 1.13 seterusnya; keperluan Inden Kerja, EFT dan notifikasi PIC ditambah dalam skop dalaman.
2.0 (checkpoint)	13 Disember 2026	Penutupan teknikal Modul 1.13, 26/26 pengesahan manual lulus; enam dashboard telah diuji secara berperingkat; Modul 1.14 seterusnya; tiada pindaan skop.
2.0 (checkpoint)	14 Disember 2026	Penutupan teknikal Modul 1.14, 343/343 pengesahan lulus; 31 rekod simulasi dibersihkan; dua migration diarkibkan; Modul 1.15 seterusnya; tiada pindaan skop.
2.0 (checkpoint)	14 Disember 2026	Penutupan teknikal Modul 1.15, 79/79 pengesahan manual lulus; integriti akses dan release gates diperiksa; Modul 1.16 seterusnya; tiada pindaan skop.
2.0 (checkpoint)	14 Disember 2026	Penutupan teknikal Modul 1.16, 145/145 pengesahan lulus (55 automatik dan 90 manual); batasan pengujian visual direkodkan; Modul 1.17 seterusnya; tiada pindaan skop.
2.0 (checkpoint)	15 Disember 2026	Penutupan teknikal Modul 1.17, 115/115 pengesahan lulus dan 12 polisi cache diluluskan; batasan peranti dan cache direkodkan; Modul 1.18 seterusnya; tiada pindaan skop.
Master Roadmap V2.0 merupakan rujukan
skop pembangunan semasa.
Sebarang kandungan roadmap terdahulu
selepas bahagian ini hendaklah dianggap
sebagai rekod sejarah perancangan.
---
ARKIB ROADMAP VERSI TERDAHULU
Kandungan selepas tajuk ini dikekalkan
sebagai rekod sejarah dan tidak mengatasi
ketetapan Master Roadmap V2.0.
UPP ONE
Development Roadmap
Phase 0 - System Planning
[x] 0.1 Objectives, Vision and Scope
[x] 0.2 Branding and Visual Identity
[x] 0.3 Platform and Account Preparation
[x] 0.4 User Roles and Organisation
[x] 0.5 Access Control Planning
[x] 0.6 Database Architecture
[x] 0.7 Document Storage Architecture
[x] 0.8 Notification Architecture
[x] 0.9 Security, Backup and Migration Planning
[ ] 0.10 Repository and Development Setup
[ ] 0.11 Final Architecture Review
Phase 1 - Application Foundation
Authentication
User Profiles
Role-Based Dashboards
Navigation
Notification Centre
Responsive Interface
PWA Installation
Future Development
Phase 2: Correspondence Management
Phase 3: Document Management
Phase 4: Task Management
Phase 5: Project Management
Phase 6: Budget Management
Phase 7: Calendar and Activities
Phase 8: Analytics and Reporting
Phase 9: School Management Integration
Development Principles
Modular architecture
Minimum development cost
Centralised database
Role-based access control
Secure document storage
Audit trail
Data portability
Incremental development and testing
Synthetic data only during prototyping
Project Status
Phase 0 - System Planning
Status: In Progress
2.0 (checkpoint)	15 Disember 2026	Penutupan teknikal Modul 1.18 dan Fasa 1 selepas commit; 8/8 pengesahan integrasi lulus; keputusan kesediaan diluluskan; semua release gates dikekalkan; Modul 2.1 seterusnya; tiada pindaan skop.
