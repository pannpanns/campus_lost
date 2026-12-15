# Breakdown Tugas (TASKS.md) — CampusLost

Setiap anggota mengerjakan task sesuai ID pada tabel di bawah ini menggunakan branch Git pribadi dan menyebut ID task pada pesan commit (misal: `T07: buat katalog temuan dengan filter kategori & area`).

> **Pembagian Resmi Tim 4 Anggota (15 Layar Aktif):** 3 layar Modul 5 (`lib/features/admin_ops/`) dibagi ke 3 anggota yang alurnya paling terhubung (`T13` → pemilik Modul Laporan, `T14` → pemilik Modul Klaim, `T15` → pemilik Modul Akun & Aktivitas), sementara pemilik Modul 3 memimpin integrasi & skenario demo `T16`.

---

## Ringkasan Pembagian Modul (Siap Salin ke Form 5)

| No | NIM & Nama Mahasiswa | GitHub | ID Task & Modul | Folder / File Utama |
|---|---|---|---|---|
| 1 | `2415051069` — Putu Evan Jagadish Satriana | `@pannpanns` | `T01`–`T03` (Akun & Aktivitas) + `T15` (Admin: Serah Terima) | `lib/features/auth_activity/`, `lib/features/admin_ops/screens/handover_screen.dart` |
| 2 | `2415051097` — I Putu Agus Martha Jaya | `@agusmarthajaya-lab` | `T04`–`T06` (Laporan & Draf SQLite) + `T13` (Admin: Penerimaan Barang) | `lib/features/report_draft/`, `lib/features/admin_ops/screens/receive_items_screen.dart` |
| 3 | `2415051083` — Moch Rafael Firzallah | `@rafaelfirzallah-30` | `T07`–`T09` (Katalog & Pencocokan) + Koordinator `T16` | `lib/features/catalog_match/`, `test/` |
| 4 | `2415051020` — I Putu Anggara Rega Daffiary | `@anggara-oss` | `T10`–`T12` (Klaim & Pengambilan) + `T14` (Admin: Pemeriksaan Klaim) | `lib/features/claim_pickup/`, `lib/features/admin_ops/screens/review_claims_screen.dart` |

---

## Daftar Task Ber-ID (`T00` – `T16`)

### Fondasi Bersama
- [ ] **T00 — Setup Proyek Flutter, `lib/core/`, Supabase Schema & Uji Akses 2 Bucket Storage**
  * **PIC:** Bersama (dipimpin Ketua)
  * **Target:** `pubspec.yaml`, `lib/main.dart`, `lib/app.dart`, `lib/core/**`, eksekusi `docs/supabase_schema.sql` (5 tabel, RLS, 5 RPC, dan 2 bucket Storage aktif: `public-item-photos` & `private-evidence`), seed 1 akun `admin`.
  * **Kriteria Uji:** Aplikasi berjalan dengan `--dart-define` tanpa secret hardcode; 5 tabel, 5 RPC, dan RLS aktif di Supabase; **teruji akses kedua bucket Storage** (mahasiswa tidak bisa membaca file di `private-evidence` milik akun lain, admin & pemilik bisa lewat *signed URL*, sedangkan `public-item-photos` dapat dibaca publik); widget `LoadingView`, `EmptyStateView`, `ErrorRetryView` siap dipakai.

---

### Modul 1 — Akun & Aktivitas Pengguna (`lib/features/auth_activity/`)
**PIC:** Putu Evan Jagadish Satriana (`2415051069`)

- [x] **T01 — Layar 01: Masuk (Login) & Role Routing**
  * **Target:** `auth_repository.dart`, `auth_provider.dart`, `login_screen.dart`
  * **Kriteria Uji:** Menolak email/password kosong atau spasi; salah kredensial tampilkan pesan error jelas; login `student` masuk Shell Mahasiswa dan `admin` masuk Shell Petugas Pos.
- [x] **T02 — Layar 02: Daftar Mahasiswa**
  * **Target:** `register_screen.dart`, method register pada `auth_provider.dart` & `auth_repository.dart`
  * **Kriteria Uji:** Validasi NIM angka unik (6–20 digit), nama min. 3 karakter, fakultas/prodi, email valid (bebas domain), password min. 6 karakter; profil tersimpan dengan `role = 'student'` tanpa OTP email.
- [x] **T03 — Layar 03: Aktivitas Saya (+ Menu Tentang Tim)**
  * **Target:** `activity_repository.dart`, `activity_provider.dart`, `my_activity_screen.dart`, `about_team_sheet.dart`
  * **Kriteria Uji:** Menampilkan daftar laporan kehilangan, temuan, dan klaim milik akun sendiri + badge status terbaru (notifikasi in-app); edit/hapus hanya aktif untuk temuan `pending_pos` dan laporan kehilangan `open` yang **belum dipakai di klaim mana pun** (teruji RLS); menu **Tentang Tim** menampilkan Nama, NIM, dan pembagian layar seluruh anggota.

---

### Modul 2 — Pembuatan Laporan & Draf SQLite (`lib/features/report_draft/`)
**PIC:** I Putu Agus Martha Jaya (`2415051097`)

- [x] **T04 — Layar 04: Lapor Kehilangan**
  * **Target:** `report_repository.dart`, `report_provider.dart`, `report_lost_screen.dart`
  * **Kriteria Uji:** Form kategori, judul, deskripsi, tanggal, GPS + *fallback* gedung manual (tidak *crash* saat izin GPS ditolak), foto opsional terkompresi; tombol Kirim atau Simpan Draf berfungsi; gagal koneksi otomatis menawarkan simpan ke SQLite.
- [x] **T05 — Layar 05: Lapor Temuan (Ciri Publik vs Rahasia + Foto Privat)**
  * **Target:** `report_found_screen.dart`, unggah foto asli ke `private-evidence/found/<user_id>/`, panggil RPC atomik `create_found_report_with_secret`
  * **Kriteria Uji:** Memisahkan deskripsi publik dan **ciri rahasia** (tersimpan atomik ke `reports` + `report_private_details`); foto wajib terkompresi (< 1 MB) dan masuk bucket privat sejak awal (`public_photo_url` tetap `null` sampai dimoderasi Admin); bila koneksi mati saat kirim, laporan & path foto lokal tersimpan aman ke SQLite atas `user_id` aktif.
- [x] **T06 — Layar 06: Draf Lokal (SQLite per Akun)**
  * **Target:** `draft_repository.dart`, `draft_provider.dart`, `local_drafts_screen.dart`
  * **Kriteria Uji:** Hanya menampilkan draf milik `user_id` akun yang sedang login (aman saat ganti akun di 1 HP); draf & foto tetap muncul setelah aplikasi ditutup dan dibuka ulang; bisa edit & hapus draf; **jika file foto lokal terhapus, draf Lapor Temuan (`found`) wajib diganti/foto ulang sebelum kirim, sedangkan draf Lapor Kehilangan (`lost`) boleh dilanjutkan tanpa foto**; draf baru ditandai `sent` setelah unggah foto (jika wajib) dan RPC/insert Supabase dengan `client_draft_id` berhasil lengkap (hanya 1 laporan tercatat).

---

### Modul 3 — Pencarian & Pencocokan (`lib/features/catalog_match/`)
**PIC:** Moch Rafael Firzallah (`2415051083`)

- [x] **T07 — Layar 07: Katalog Temuan**
  * **Target:** `catalog_repository.dart`, `catalog_provider.dart`, `catalog_screen.dart`
  * **Kriteria Uji:** Hanya menampilkan temuan berstatus `published`; mendukung pencarian teks + filter kategori & area; menangani *loading*, *empty state*, dan *error + retry*.
- [x] **T08 — Layar 08: Detail Barang**
  * **Target:** `item_detail_screen.dart`
  * **Kriteria Uji:** Menampilkan foto publik (atau placeholder jika disembunyikan admin), ciri umum, area, tanggal, status di pos, dan tombol **Ajukan Klaim** (nonaktif jika barang milik penemu sendiri); ciri rahasia tidak pernah tampil.
- [x] **T09 — Layar 09: Kandidat untuk Laporan Saya**
  * **Target:** `match_provider.dart`, `candidate_matches_screen.dart`
  * **Kriteria Uji:** Memilih 1 laporan kehilangan milik pengguna, menampilkan temuan `published` berkategori sama yang diurutkan berdasarkan prioritas area & selisih tanggal (≤ 3 hari), lengkap dengan label alasan kecocokan pada kartu. *Demo:* siapkan 2 temuan berkategori sama dengan area/tanggal berbeda untuk menunjukkan mengapa kandidat yang lebih sesuai muncul lebih atas.

---

### Modul 4 — Klaim & Pengambilan Mahasiswa (`lib/features/claim_pickup/`)
**PIC:** I Putu Anggara Rega Daffiary (`2415051020`)

- [x] **T10 — Layar 10: Ajukan Klaim**
  * **Target:** `claim_repository.dart`, `claim_provider.dart`, `submit_claim_screen.dart`
  * **Kriteria Uji:** Mengisi ciri khusus, opsional menautkan `lost_report_id` (hanya menawarkan laporan kehilangan `open` milik pengaju sendiri — diverifikasi RLS), opsional unggah bukti foto ke `private-evidence/claims/<claimant_id>/`; menolak spasi kosong; memblokir klaim ganda pada barang yang sama.
- [x] **T11 — Layar 11: Detail & Tindak Lanjut Klaim**
  * **Target:** `claim_detail_screen.dart`, panggil RPC `submit_additional_claim_proof`
  * **Kriteria Uji:** Menampilkan jawaban/bukti awal (read-only), status klaim, & catatan/alasan admin; jika status `need_more_proof`, pengguna hanya dapat **menambahkan** catatan/foto bukti susulan lewat RPC `submit_additional_claim_proof` tanpa mengubah bukti awal lalu status kembali `pending`; jika `rejected` tetap menampilkan alasan admin dan tanpa tombol klaim ulang.
- [ ] **T12 — Layar 12: Pengambilan Saya**
  * **Target:** `my_pickup_screen.dart`
  * **Kriteria Uji:** Saat klaim `approved`, tampilkan lokasi pos, jam layanan, dan `pickup_code` unik; setelah serah terima (`completed`), tampilkan bukti serah terima (nama penerima, petugas, dan waktu pengambilan).

---

### Modul 5 — Operasional Petugas Pos (`lib/features/admin_ops/`)
**Pembagian PIC (Tim 4 Orang):** `T13` → `2415051097`, `T14` → `2415051020`, `T15` → `2415051069`

- [x] **T13 — Layar 13: Penerimaan Barang (Admin)**
  * **PIC:** I Putu Agus Martha Jaya (`2415051097`)
  * **Target:** `receive_items_screen.dart` + method penerimaan fisik & moderasi di `admin_ops_provider.dart` & `admin_ops_repository.dart`
  * **Kriteria Uji:** Menampilkan antrean temuan `pending_pos` dan `received`, ciri rahasia, dan foto asli penemu (via *signed URL* dari `private-evidence`); admin dapat mencatat barang fisik diterima terlebih dahulu (`pending_pos` → `received`), lalu menyunting deskripsi publik, menyembunyikan foto penemu, atau menyalin/mengunggah foto aman pilihan admin ke `public-item-photos` sebelum menerbitkan (`published`) atau menolak (`rejected`).
- [ ] **T14 — Layar 14: Pemeriksaan Klaim (Admin)**
  * **PIC:** I Putu Anggara Rega Daffiary (`2415051020`)
  * **Target:** `review_claims_screen.dart` + method review klaim di `admin_ops_provider.dart` & `admin_ops_repository.dart`
  * **Kriteria Uji:** Menampilkan perbandingan jawaban awal + bukti susulan + foto bukti privat (*signed URL* dari `private-evidence`) vs ciri rahasia penemu; admin dapat memanggil RPC `approve_claim_exclusively` (menghasilkan `pickup_code` & menolak klaim lain), meminta bukti tambahan **maks. 1 kali** lewat RPC `request_more_claim_proof`, atau menolak dengan alasan.
- [x] **T15 — Layar 15: Serah Terima (Admin)**
  * **PIC:** Putu Evan Jagadish Satriana (`2415051069`)
  * **Target:** `handover_screen.dart` + method serah terima di `admin_ops_provider.dart` & `admin_ops_repository.dart`
  * **Kriteria Uji:** Mencari klaim `approved` berdasarkan `pickup_code`, verifikasi nama & NIM penerima, memanggil RPC `complete_handover` satu kali; status berubah atomik ke `completed`/`handed_over` (serta `resolved` pada `lost_report_id` bila tertaut), riwayat tercatat, dan barang hilang dari katalog.

---

### Integrasi, Pengujian & Rilis
- [ ] **T16 — Pengujian Gabungan, Worksheet Form 1–6 & Rilis APK**
  * **PIC:** Koordinator: Moch Rafael Firzallah (`2415051083`), bersama seluruh anggota
  * **Target:** `test/**` (unit test *Fake Repository*), `flutter analyze`, uji manual di HP nyata (**4 akun uji** untuk skenario klaim ganda — A pemilik, B penemu, C pengaju lain, Admin — serta 2 temuan berkategori sama beda area/tanggal untuk demo Layar 09), build `app-release.apk` di GitHub Releases, video demo 5–6 menit (3 akun utama), dan PDF Worksheet Form 1–6 sebelum **19 Desember 2026**.
  * **Kriteria Uji:** `flutter analyze` bersih (0 error), seluruh automated test lulus, 4 skenario uji utama & demo 3 akun berjalan mulus di APK rilis.
