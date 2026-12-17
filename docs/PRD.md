# Product Requirements Document (PRD) — CampusLost

**Mata Kuliah:** Pengembangan Aplikasi Mobile — Universitas Pendidikan Ganesha (Undiksha)  
**Batas Pengumpulan:** Sabtu, 19 Desember 2026  
**Versi:** 1.0 (UAS — 1 Kampus, 1 Pos Pengambilan, 2 Peran, 4 Anggota, 15 Layar Aktif)

---

## 1. Ringkasan Produk & Identitas Tim

**CampusLost** adalah aplikasi Android (Flutter + Supabase + SQLite) untuk melaporkan, mencari, memverifikasi kepemilikan, dan mencatat pengembalian barang hilang di lingkungan kampus secara terpusat.

| No | Nama Mahasiswa | NIM | Username GitHub | Modul & Layar |
|---|---|---|---|---|
| 1 | Putu Evan Jagadish Satriana | 2415051069 | `@pannpanns` | Modul 1 — Akun & Aktivitas (Layar 01–03) + Admin Layar 15 (Serah Terima) |
| 2 | I Putu Agus Martha Jaya | 2415051097 | `@agusmarthajaya-lab` | Modul 2 — Laporan & Draf SQLite (Layar 04–06) + Admin Layar 13 (Penerimaan Barang) |
| 3 | Moch Rafael Firzallah | 2415051083 | `@rafaelfirzallah-30` | Modul 3 — Katalog & Pencocokan (Layar 07–09) + Koordinator Integrasi & Demo (`T16`) |
| 4 | I Putu Anggara Rega Daffiary | 2415051020 | `@anggara-oss` | Modul 4 — Klaim & Pengambilan (Layar 10–12) + Admin Layar 14 (Pemeriksaan Klaim) |

---

## 2. Masalah, Rumusan Masalah & Tujuan

* **Permasalahan Nyata:** Informasi barang hilang dan temuan di kampus tersebar di berbagai grup chat sehingga pemilik dan penemu sering tidak saling bertemu. Saat seseorang mengaku sebagai pemilik, tidak ada mekanisme terstruktur untuk memeriksa kebenaran kepemilikan maupun mencatat apakah barang sudah benar-benar diambil.
* **Rumusan Masalah:** Bagaimana membantu warga kampus mempertemukan laporan kehilangan dengan barang temuan, memeriksa kepemilikan secara aman melalui ciri rahasia, dan mencatat serah terima di pos pengambilan?
* **Tujuan:** Menyediakan satu katalog temuan kampus yang terverifikasi pos, memisahkan ciri umum (publik) dari ciri rahasia (privat), dan memberi jejak status yang jelas dari *ditemukan* hingga *sudah diambil*.

---

## 3. Peran & Aturan Bisnis Kunci

### Peran Pengguna
* **Mahasiswa (`student`):** Mendaftar & masuk, membuat laporan kehilangan/temuan, menyimpan & mengirim ulang draf offline, mencari katalog, memeriksa kandidat laporan, mengajukan klaim & bukti tambahan, serta melihat petunjuk/bukti pengambilan. Satu akun dapat menjadi penemu pada satu kasus dan pemilik pada kasus lain.
* **Admin / Petugas Pos (`admin`):** Menerima barang fisik dari penemu, memoderasi data/foto publik sebelum terbit, memeriksa klaim dengan membandingkan ciri rahasia, dan mencatat serah terima barang. Akun admin disiapkan langsung di Supabase (*seeding*).

### Aturan Bisnis & Keamanan (Hasil Keputusan Tim)
1. **Pemisahan Ciri Publik vs Rahasia & Penyimpanan Foto Asli:** Katalog hanya menampilkan ciri umum (misal: *"Kunci motor di sekitar perpustakaan"*). Ciri rahasia disimpan di tabel terpisah `report_private_details`, dan **foto asli penemu diunggah sejak awal ke bucket privat (`private-evidence`)** yang hanya dapat dibaca oleh penemu dan admin.
2. **Hak Ubah/Hapus Ketat Berbasis Status (RLS & RPC):**
   * Laporan temuan hanya boleh diubah/dihapus penemu saat status `pending_pos`.
   * Laporan kehilangan hanya boleh diubah/dihapus pemiliknya saat status `open` **dan belum pernah dipakai pada klaim mana pun** (`lost_report_id`). Saat mengajukan klaim dengan menautkan laporan kehilangan, sistem memverifikasi `lost_report_id` adalah laporan `lost` berstatus `open` milik pengaju sendiri.
   * Saat admin meminta tambahan bukti (`need_more_proof`, **maksimal 1 kali per klaim** melalui `request_more_claim_proof`), mahasiswa **hanya boleh menambahkan** catatan/lampiran susulan sekali lewat operasi khusus (`submit_additional_claim_proof`) tanpa dapat mengubah jawaban/bukti klaim awal, lalu status kembali ke `pending`. Pengaju tetap dapat membaca alasan admin jika klaim ditolak.
   * Setiap mahasiswa maksimal mengajukan **1 klaim per barang temuan**; jika ditolak, tidak dapat mengajukan klaim ulang pada barang yang sama.
3. **Penerimaan Fisik & Moderasi Pos Terpisah (Layar 13):** Alur barang temuan memisahkan status **`pending_pos` → `received` → `published`**. Admin dapat terlebih dahulu mencatat barang fisik diterima di pos (`received`, yang otomatis mengunci laporan penemu), lalu menyunting deskripsi publik, menyembunyikan foto penemu, atau mengunggah foto publik aman ke `public-item-photos` sebelum menerbitkannya ke katalog (`published`).
4. **Draf Offline Anti-Duplikat per Akun (Layar 04–06):** Kedua form (Kehilangan & Temuan) dapat disimpan ke SQLite secara manual atau otomatis saat gagal koneksi dengan menyimpan **`user_id` pemilik draf** (draf difilter sesuai akun aktif agar aman saat beberapa akun demo bergantian di 1 HP). Jika file foto lokal terhapus sebelum dikirim ulang: **draf Lapor Temuan wajib memotret ulang**, sedangkan **draf Lapor Kehilangan boleh dilanjutkan tanpa foto**. Draf baru ditandai terkirim setelah unggah foto (jika wajib) dan penyimpanan atomik laporan + ciri rahasia (`create_found_report_with_secret`) berhasil lengkap dengan `client_draft_id` unik.
5. **Registrasi Mahasiswa (Layar 02):** Memvalidasi format NIM (angka & unik di database), email valid (bebas domain untuk kelancaran demo 3 akun), nama lengkap, dan fakultas/prodi; langsung aktif tanpa OTP email.
6. **Status Terpisah & Eksklusivitas Klaim:** Hanya **1 klaim** yang dapat disetujui per barang temuan (klaim lain otomatis ditolak). Status **`approved` (Klaim Disetujui)** dan **`handed_over` / `completed` (Sudah Diambil)** dipisahkan secara tegas.

---

## 4. User Stories & Acceptance Criteria (Siap Salin ke Form 3)

| ID | User Story | Kriteria Berhasil (*Acceptance Criteria*) |
|---|---|---|
| **US-01** | Sebagai mahasiswa, saya ingin mendaftar dengan NIM unik dan masuk ke aplikasi, agar aktivitas laporan dan klaim saya tercatat pada akun pribadi sesuai peran. | Validasi NIM angka unik & email berjalan; login gagal menampilkan pesan jelas; pengguna `student` masuk beranda mahasiswa dan `admin` masuk beranda pos. |
| **US-02** | Sebagai mahasiswa, saya ingin membuat laporan kehilangan atau temuan lengkap dengan foto, lokasi (GPS/manual), dan ciri rahasia, agar informasi barang terdata rapi. | Form menolak input kosong/spasi; GPS ditolak otomatis fallback ke pilihan gedung manual; ciri rahasia tersimpan di `report_private_details` dan tidak muncul di katalog publik. |
| **US-03** | Sebagai mahasiswa yang kehilangan koneksi, saya ingin laporan tersimpan sebagai draf lokal SQLite dan bisa dikirim ulang saat online, agar laporan dan foto tidak hilang. | Draf tersimpan per `user_id` dan tetap ada setelah aplikasi ditutup; bila file foto lokal terhapus, **draf Lapor Temuan wajib memotret ulang** sedangkan **draf Lapor Kehilangan boleh dilanjutkan tanpa foto**; kirim ulang hanya menciptakan 1 baris di Supabase. |
| **US-04** | Sebagai mahasiswa, saya ingin menelusuri katalog temuan dan melihat kandidat otomatis untuk laporan kehilangan saya, agar cepat menemukan barang yang cocok. | Katalog hanya menampilkan temuan berstatus `published` dengan pencarian & filter kategori/area; Layar 09 menampilkan kandidat kategori sama yang memprioritaskan area & tanggal sesuai beserta alasan kecocokan. |
| **US-05** | Sebagai mahasiswa, saya ingin mengajukan klaim dengan menyebutkan ciri rahasia dan bukti opsional serta menindaklanjuti permintaan bukti admin, agar kepemilikan saya dapat diverifikasi. | Mahasiswa tidak bisa klaim barang yang sama dua kali; bukti klaim tersimpan di bucket privat; saat status `need_more_proof`, mahasiswa dapat mengunggah tambahan bukti di Layar 11. |
| **US-06** | Sebagai admin pos, saya ingin menerima barang fisik, memoderasi teks/foto publik, dan menerbitkan temuan, agar hanya barang yang benar-benar ada di pos dan aman yang tayang di katalog. | Admin melihat antrean `pending_pos`, mencatat penerimaan fisik (`received`), lalu dapat menyunting deskripsi publik / menyembunyikan foto / mengunggah foto aman ke `public-item-photos` sebelum menerbitkan ke `published`. |
| **US-07** | Sebagai admin pos, saya ingin memeriksa klaim dengan membandingkannya terhadap ciri rahasia penemu lalu menyetujui, meminta bukti, atau menolak dengan alasan, agar barang diserahkan ke pemilik yang sah. | Admin melihat ciri rahasia & bukti klaim; permintaan bukti tambahan dibatasi **maks. 1 kali per klaim** (`request_more_claim_proof`); maksimal 1 klaim dapat berstatus `approved` (menghasilkan `pickup_code` dan menolak klaim lain yang masih menunggu). |
| **US-08** | Sebagai admin pos dan mahasiswa, saya ingin melihat petunjuk pengambilan dan mencatat serah terima fisik satu kali, agar jelas barang sudah dibawa pulang dan keluar dari katalog aktif. | Mahasiswa melihat pos, jam layanan, dan `pickup_code` di Layar 12; admin mencatat serah terima di Layar 15; status berubah ke `completed`/`handed_over` secara atomik dan barang hilang dari katalog. |

---

## 5. Daftar 15 Layar Fungsional (Siap Salin ke Form 4)

| No | Nama Layar | Fungsi Utama & Data yang Diolah | Terkait Story |
|---|---|---|---|
| 01 | **Masuk (Login)** | Autentikasi email & password Supabase Auth, validasi input, arahkan sesuai `profiles.role`. | US-01 |
| 02 | **Daftar Mahasiswa** | Registrasi akun `student`, validasi NIM angka unik, nama, fakultas/prodi, email, password. | US-01 |
| 03 | **Aktivitas Saya (+ Tentang Tim)** | Daftar laporan kehilangan, temuan, klaim, notifikasi status in-app, aksi edit/hapus (sebelum masuk pos), dan menu **Tentang Tim** (NIM & pembagian layar). | US-01, US-05, US-08 |
| 04 | **Lapor Kehilangan** | Form kategori, judul, deskripsi, tanggal, area/GPS (fallback manual), foto opsional, tombol Kirim / Simpan Draf. | US-02, US-03 |
| 05 | **Lapor Temuan** | Form kategori, judul, deskripsi publik, **ciri rahasia**, foto wajib (kamera/galeri + kompresi), GPS/area manual, Simpan Draf otomatis saat offline. | US-02, US-03 |
| 06 | **Draf Lokal (SQLite)** | Daftar draf tersimpan di SQLite; buka, ubah, hapus, cek keberadaan foto lokal, dan kirim ulang anti-duplikat. | US-03 |
| 07 | **Katalog Temuan** | Daftar temuan berstatus `published` dengan pencarian judul/deskripsi dan filter kategori & area. | US-04 |
| 08 | **Detail Barang** | Tampilkan foto publik (jika ada), ciri umum, area, tanggal, status di pos, dan tombol Ajukan Klaim. | US-04, US-05 |
| 09 | **Kandidat untuk Laporan Saya** | Pilih laporan kehilangan milik pengguna, tampilkan temuan relevan berurutan berdasarkan kecocokan kategori, area, dan tanggal beserta alasan kecocokan. | US-04 |
| 10 | **Ajukan Klaim** | Form isian ciri khusus/rahasia dengan kata sendiri, lampiran bukti foto opsional (bucket privat), dan validasi 1 klaim per barang. | US-05 |
| 11 | **Detail & Tindak Lanjut Klaim** | Pantau status klaim (`pending`, `need_more_proof`, `approved`, `rejected`, `completed`), baca catatan admin, dan kirim bukti tambahan jika diminta. | US-05 |
| 12 | **Pengambilan Saya** | Tampilkan lokasi pos, jam layanan, dan `pickup_code` untuk klaim `approved`; tampilkan bukti serah terima (waktu & petugas) setelah `completed`. | US-08 |
| 13 | **Penerimaan Barang (Admin)** | Antrean temuan `pending_pos` & `received`; catat penerimaan fisik (`received`), cek ciri rahasia, edit deskripsi publik / sembunyikan foto / unggah foto aman pengganti ke `public-item-photos`, lalu terbitkan (`published`) atau tolak. | US-06 |
| 14 | **Pemeriksaan Klaim (Admin)** | Daftar klaim masuk; bandingkan jawaban pengaju & foto bukti terhadap ciri rahasia penemu; putuskan Setujui (eksklusif), Minta Tambahan Bukti, atau Tolak dengan alasan. | US-07 |
| 15 | **Serah Terima (Admin)** | Cari `pickup_code` / daftar klaim `approved`, verifikasi nama & NIM penerima, konfirmasi serah terima atomik, dan lihat riwayat serah terima. | US-08 |

---

## 6. Kebutuhan Non-Fungsional & Explicit Non-Goals

* **Arsitektur & Kualitas Kode:** Pola `Screen → Provider → Repository` dengan struktur *Feature-First* (5 folder modul untuk tim 4 anggota); setiap layar wajib memiliki validasi input (*trim*), *loading state*, *empty state*, dan *error + retry*.
* **Keamanan:** Supabase RLS aktif di seluruh 5 tabel; foto publik hasil moderasi (`public-item-photos`) dipisah dari foto asli penemu & bukti klaim privat (`private-evidence`); penambahan bukti klaim dan penyimpanan temuan + ciri rahasia memakai RPC atomik; kredensial Supabase disuntikkan via `--dart-define` (nol *hardcode* secret).
* **Performa & Perangkat:** Kompresi gambar di klien (< 1 MB); izin GPS ditolak tidak membuat aplikasi *crash* (fallback dropdown gedung/area).
* **Explicit Non-Goals (Di Luar Cakupan UAS):** Tidak ada peta interaktif (Google Maps/OSM), tidak ada *push notification* FCM, tidak ada *live chat* 1-on-1, tidak ada multi-kampus/multi-pos, dan tidak ada pencocokan AI/ML.

---

## 7. Ukuran Keberhasilan & Skenario Demo (5–6 Menit)

### Skenario Uji Wajib
1. **Offline Draft:** Penemu mengisi Lapor Temuan lalu mematikan WiFi → draf & foto tetap ada setelah aplikasi dibuka ulang → saat online & dikirim ulang hanya 1 laporan tercatat.
2. **Keamanan Ciri Rahasia:** Temuan yang diterbitkan admin muncul di katalog tanpa menampilkan ciri rahasia; percobaan edit/hapus laporan orang lain atau laporan yang sudah masuk pos ditolak oleh RLS.
3. **Klaim Ganda (4 Akun Uji):** Menggunakan 4 akun (Mahasiswa A pemilik, Mahasiswa B penemu, Mahasiswa C pengaju klaim lain, dan Admin pos) — A dan C sama-sama mengklaim barang temuan B → admin memeriksa keduanya dan hanya bisa menyetujui 1 klaim (klaim kedua otomatis ditolak). *(Video demo utama 5–6 menit tetap cukup 3 akun: A, B, dan Admin).*
4. **Serah Terima:** Admin mencatat serah terima satu kali → status pada pemilik berubah menjadi *Sudah Diambil* lengkap dengan bukti waktu/petugas dan barang hilang dari katalog aktif.

### Alur Demo 3 Akun (Kunci Motor + Perbandingan Kandidat Layar 09)
*Persiapan data demo:* Siapkan **minimal dua temuan berkategori sama** (misal dua kunci motor) dengan area atau tanggal berbeda agar pada Layar 09 terlihat jelas mengapa kandidat yang cocok area & tanggalnya muncul di urutan teratas.

1. **Mahasiswa A** login → membuat laporan kehilangan kunci di sekitar Perpustakaan.
2. **Mahasiswa B** login → memotret kunci temuan (masuk ke `private-evidence`), mengisi ciri rahasia (*tulisan di balik gantungan*), mematikan koneksi sehingga tersimpan di Draf SQLite milik akun B → menyalakan koneksi dan mengirim ulang dari Layar 06.
3. **Admin Pos** login → menerima barang di Layar 13, memastikan foto/deskripsi publik aman lalu menerbitkan foto publik ke `public-item-photos` dan status `published`.
4. **Mahasiswa A** membuka Kandidat (Layar 09) → melihat 2 kandidat kunci dengan urutan prioritas dan alasan kecocokan → membuka detail barang → mengajukan klaim (menautkan laporan kehilangan A) dengan menyebutkan tulisan di balik gantungan.
5. **Admin Pos** membandingkan klaim dengan ciri rahasia di Layar 14 → menyetujui klaim → mencatat serah terima di Layar 15 saat A datang.
6. **Penutup:** Akun A menampilkan bukti *Sudah Diambil* di Layar 12, laporan kehilangan A berubah *Selesai* (`resolved`), dan kunci tidak lagi muncul di Katalog (Layar 07).
