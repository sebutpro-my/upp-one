# UPP ONE V1.3 — Pemantauan projek

- **No. sebut harga / rujukan:** diisi manual, unik (kecuali projek dibatalkan) dan
  menjadi nombor utama. Mengubah nombor sahaja tidak memerlukan kelulusan semula.
- **Senarai semak dokumen:** SST dan Surat Tawaran, Inden Kerja, Dokumen Tuntutan Bayaran.
- **Pemantauan:** lawatan tapak, mula kerja, pemantauan, siap kerja, penyerahan.
- **Gambar:** maksimum 12 setiap lawatan, dikecilkan dalam pelayar kepada JPEG 1600px;
  lokasi GPS dibuang. Bucket `upp-project-photos` persendirian dan dikawal RLS.

Yang boleh merekod: PIC projek, dan semua Pentadbiran bagi semua projek, kerana seorang
kerani membantu beberapa PIC. Semua peranan dengan `projects.view` boleh melihat.
Projek yang ditutup atau dibatalkan tidak boleh direkod.

## Pemasangan
**Migration mesti dijalankan sebelum deploy aplikasi.** Aplikasi lama terus berfungsi
selepas migration. Staging: `20270102000100`, ujian `M01-M09 PASS`. Tiada pilihan
workflow baharu; ciri ini mengikut `enable_projects`.

Backup `pg_dump` tidak mengandungi fail gambar; hanya rekodnya.

## V1.3.1 — Pembetulan muat naik gambar
Membuka kamera atau galeri menghantar aplikasi ke latar belakang; semakan akses kemudian
membuang skrin projek bersama gambar yang dipilih. Muat naik kini dimiliki oleh navigasi
projek bagi sesi yang sama, bukan skrin. Tiada perubahan database.
