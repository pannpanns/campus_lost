# Arsitektur Teknis — CampusLost

Dokumen ini menjadi kontrak arsitektur bersama bagi seluruh anggota tim agar struktur kode, navigasi, database Supabase, SQLite lokal, dan pengujian tetap seragam di seluruh 15 layar.

---

## 1. Struktur Folder (*Feature-First* — 5 Modul)

```text
lib/
├── main.dart
├── app.dart                         # MaterialApp, MultiProvider, AuthGate (routing sesuai role)
├── core/
│   ├── config/
│   │   └── app_env.dart             # Baca SUPABASE_URL & SUPABASE_ANON_KEY via --dart-define
│   ├── constants/
│   │   └── campus_constants.dart    # Kategori barang, daftar gedung/area kampus, info & jam pos
│   ├── models/
│   │   ├── user_profile.dart
│   │   ├── report_model.dart
│   │   ├── claim_model.dart
│   │   ├── handover_model.dart
│   │   └── local_draft_model.dart
│   ├── services/
│   │   ├── supabase_service.dart    # Inisialisasi client tunggal
│   │   ├── local_db_service.dart    # Singleton SQLite (tabel local_drafts)
│   │   ├── media_service.dart       # Kamera/galeri + kompresi gambar (< 1 MB)
│   │   └── location_service.dart    # Ambil GPS dengan fallback manual (anti-crash)
│   └── widgets/
│       ├── loading_view.dart
│       ├── empty_state_view.dart
│       └── error_retry_view.dart
└── features/
    ├── auth_activity/               # Anggota 1 (2415051069) — Layar 01, 02, 03 (+ Tentang Tim)
    │   ├── repositories/
    │   ├── providers/
    │   └── screens/
    ├── report_draft/                # Anggota 2 (2415051097) — Layar 04, 05, 06
    │   ├── repositories/
    │   ├── providers/
    │   └── screens/
    ├── catalog_match/               # Anggota 3 (2415051083) — Layar 07, 08, 09
    │   ├── repositories/
    │   ├── providers/
    │   └── screens/
    ├── claim_pickup/                # Anggota 4 (2415051020) — Layar 10, 11, 12
    │   ├── repositories/
    │   ├── providers/
    │   └── screens/
    └── admin_ops/                   # Modul 5 (dibagi ke tim 4 orang: T13->2415051097, T14->2415051020, T15->2415051069)
        ├── repositories/
        ├── providers/
        └── screens/
```

### Aturan Dependensi Lapisan
```text
Screen (UI + Form Validation)
   │ memanggil aksi & listen state
   ▼
Provider (ChangeNotifier: loading, error, data, logika UI)
   │ memanggil kontrak abstrak (interface)
   ▼
Repository (Implementasi Supabase / SQLite / Storage)
```
* Setiap repository didefinisikan dengan *abstract class* agar mudah diganti *Fake Repository* pada unit test (`flutter test`).
* `Screen` tidak pernah mengimpor `supabase_flutter` atau `sqflite` secara langsung.

---

## 2. Peta Navigasi Berdasarkan Peran

1. **AuthGate (`app.dart`):**
   * Belum login → **Layar 01 (Masuk)** ↔ **Layar 02 (Daftar Mahasiswa)**.
   * Sudah login → ambil `profiles.role`:
     * **`student` (Shell Mahasiswa — 3 Tab BottomNav):**
       * Tab 1: **Layar 07 (Katalog Temuan)** → **Layar 08 (Detail Barang)** → **Layar 10 (Ajukan Klaim)**.
       * Tab 2: **Pusat Lapor & Draf** → akses **Layar 04 (Lapor Kehilangan)**, **Layar 05 (Lapor Temuan)**, dan **Layar 06 (Draf Lokal SQLite)**.
       * Tab 3: **Layar 03 (Aktivitas Saya)** → akses **Layar 09 (Kandidat untuk Laporan Saya)**, **Layar 11 (Detail & Tindak Lanjut Klaim)**, **Layar 12 (Pengambilan Saya)**, dan dialog/halaman **Tentang Tim** (NIM & pembagian layar).
     * **`admin` (Shell Petugas Pos — 3 Tab BottomNav + Tombol Profil/Logout):**
       * Tab 1: **Layar 13 (Penerimaan Barang)**.
       * Tab 2: **Layar 14 (Pemeriksaan Klaim)**.
       * Tab 3: **Layar 15 (Serah Terima)**.

---

## 3. Skema Database Supabase, Storage & RLS

Skrip siap eksekusi tersedia di [supabase_schema.sql](./supabase_schema.sql).

### Ringkasan 5 Tabel Inti
1. **`profiles`**: `id` (PK = `auth.users.id`), `nim` (UNIQUE, angka), `full_name`, `faculty_major`, `role` (`student` | `admin`), `created_at`.
2. **`reports`**: `id`, `client_draft_id` (UNIQUE NULLABLE), `user_id` (FK `profiles.id`), `type` (`lost` | `found`), `category`, `title`, `public_description`, `area_name`, `latitude`, `longitude`, `event_date`, `public_photo_url`, `status`, `created_at`, `updated_at`.
3. **`report_private_details`**: `report_id` (PK/FK `reports.id`), `secret_clue`, `original_photo_url`, `created_at`.
4. **`claims`**: `id`, `found_report_id` (FK `reports.id`), `lost_report_id` (FK `reports.id`, opsional — wajib milik pengaju jika diisi), `claimant_id` (FK `profiles.id`), `claimed_clue`, `proof_photo_url`, `additional_note`, `additional_proof_photo_url`, `additional_proof_submitted_at`, `status`, `admin_note`, `pickup_code` (UNIQUE NULLABLE), `created_at`, `updated_at`.
   * *Constraint:* `UNIQUE (found_report_id, claimant_id)` dan *partial unique index* `ON claims (found_report_id) WHERE status IN ('approved', 'completed')`.
5. **`handovers`**: `id`, `claim_id` (UNIQUE FK `claims.id`), `found_report_id` (UNIQUE FK `reports.id`), `admin_id` (FK `profiles.id`), `receiver_name`, `receiver_nim`, `handed_over_at`, `notes`.

### State Machine Status
* **Temuan (`reports.type = 'found'`):** `pending_pos` → `received` (barang fisik sudah diterima pos, menunggu/sedang moderasi teks & foto) → `published` (tayang di katalog publik) → `claimed` → `handed_over` (atau `rejected` di pos).
* **Kehilangan (`reports.type = 'lost'`):** `open` → `resolved`.
* **Klaim (`claims`):** `pending` → (maks. 1x `need_more_proof` → `pending`) → `approved` → `completed` (atau `rejected`).

### Kebijakan Keamanan (RLS, RPC & Storage)
* **Helper `public.is_admin()` (`SECURITY DEFINER`):** Menghindari rekursi saat policy mengecek peran admin di `profiles`.
* **`reports`:** Semua pengguna terautentikasi dapat melihat temuan `published` dan laporannya sendiri; mahasiswa hanya dapat `UPDATE`/`DELETE` laporan temuan saat `pending_pos`, atau laporan kehilangan saat `open` **dan belum pernah dipakai pada klaim mana pun** (`NOT EXISTS` di `claims.lost_report_id`); admin dapat memoderasi dan menerbitkan temuan.
* **`report_private_details`:** `SELECT` hanya diizinkan untuk pemilik laporan (penemu) dan admin; tidak pernah terbuka ke publik/katalog.
* **`claims`:** Pengaju hanya bisa `INSERT` 1 klaim per barang (bukan miliknya sendiri; dan jika `lost_report_id` diisi, wajib menunjuk laporan `lost` berstatus `open` milik pengaju sendiri). Mahasiswa **tidak diberi policy `UPDATE` langsung** pada `claims`; penambahan bukti saat `need_more_proof` wajib lewat RPC khusus agar jawaban & bukti awal tidak dapat diubah.
* **5 RPC Atomik (Mahasiswa & Admin):**
  * `create_found_report_with_secret(...)`: Menyimpan `reports` (`type = 'found'`, `status = 'pending_pos'`, `public_photo_url = null`) dan `report_private_details` (`secret_clue`, `original_photo_url`) secara atomik sekaligus *idempotent* berdasarkan `client_draft_id`.
  * `request_more_claim_proof(p_claim_id, p_admin_note)`: Khusus admin; meminta tambahan bukti **maksimal 1 kali per klaim** (mengecek `additional_proof_submitted_at IS NULL`) agar foto bukti susulan tidak pernah tertimpa.
  * `submit_additional_claim_proof(p_claim_id, p_additional_note, p_additional_proof_photo_url)`: Khusus pengaju saat status `need_more_proof`; menyimpan `additional_note`, `additional_proof_photo_url`, dan `additional_proof_submitted_at` (maks. 1x) tanpa mengubah `claimed_clue` & `proof_photo_url` awal, lalu mengembalikan status ke `pending`.
  * `approve_claim_exclusively(p_claim_id, p_admin_note)`: Khusus admin; menyetujui 1 klaim, membuat `pickup_code` unik, otomatis menolak klaim lain yang masih `pending`/`need_more_proof` pada barang sama, dan mengubah `reports.status` ke `claimed`.
  * `complete_handover(p_claim_id, p_receiver_name, p_receiver_nim, p_notes)`: Khusus admin; mencatat baris di `handovers`, mengubah `claims.status` ke `completed`, mengubah `reports.status` ke `handed_over`, serta mengubah `lost_report_id` (jika ada) ke `resolved`.
* **Storage Buckets (Aktif di `supabase_schema.sql`):**
  * `public-item-photos` (`public = true`): Menyimpan foto publik hasil moderasi Admin di Layar 13 (`found_public/<report_id>/*`) dan foto opsional laporan kehilangan (`lost/<user_id>/*`).
  * `private-evidence` (`public = false`): Menyimpan **foto asli penemu sejak awal** (`found/<user_id>/*`) dan **foto bukti klaim awal/susulan** (`claims/<claimant_id>/*`). Hanya bisa dibaca lewat *signed URL* oleh pemilik path dan admin. Saat moderasi Layar 13, hanya foto pilihan/pengganti dari admin yang masuk ke `public-item-photos`.

---

## 4. Skema SQLite Lokal & Alur Sinkronisasi Draf

SQLite hanya digunakan untuk tabel **`local_drafts`** (Layar 04, 05, 06):

| Kolom | Tipe | Keterangan |
|---|---|---|
| `client_draft_id` | `TEXT PRIMARY KEY` | UUID v4 dibuat di perangkat untuk *idempotency* |
| `user_id` | `TEXT NOT NULL` | ID pemilik draf (`auth.uid`); draf hanya ditampilkan untuk akun aktif (penting saat 3 akun demo bergantian di 1 HP) |
| `type` | `TEXT NOT NULL` | `'lost'` atau `'found'` |
| `category` | `TEXT NOT NULL` | Kategori barang |
| `title` | `TEXT NOT NULL` | Nama/judul singkat barang |
| `public_description` | `TEXT NOT NULL` | Deskripsi umum (publik) |
| `secret_clue` | `TEXT` | Ciri rahasia (wajib untuk `'found'`) |
| `area_name` | `TEXT NOT NULL` | Nama gedung/area kampus |
| `latitude` | `REAL` | Koordinat GPS (opsional) |
| `longitude` | `REAL` | Koordinat GPS (opsional) |
| `event_date` | `TEXT NOT NULL` | ISO-8601 tanggal kejadian |
| `local_photo_path` | `TEXT` | Path lokal foto terkompresi di penyimpanan aplikasi |
| `sync_status` | `TEXT NOT NULL` | `'draft'`, `'sending'`, atau `'sent'` |
| `updated_at` | `TEXT NOT NULL` | Waktu ubah terakhir |

**Alur Anti-Duplikat, Pemilik Draf & Foto Hilang:**
1. Seluruh query Layar 06 memfilter berdasarkan `user_id = currentUser.id` agar draf Mahasiswa A dan Mahasiswa B tidak bercampur saat demo bergantian di 1 HP.
2. Foto disalin/dikompresi ke direktori dokumen aplikasi (`getApplicationDocumentsDirectory`) agar lebih aman dari pembersihan cache.
3. Sebelum kirim ulang di Layar 06, aplikasi mengecek `File(localPhotoPath).existsSync()`:
   * Untuk draf **Lapor Temuan (`found`)**: jika file foto lokal terhapus, pengiriman **ditahan** dan pengguna **wajib memotret ulang** sebelum kirim.
   * Untuk draf **Lapor Kehilangan (`lost`)**: foto bersifat opsional, sehingga bila file foto lokal terhapus, tampil peringatan ringan dan pengguna **boleh melanjutkan pengiriman tanpa foto**.
4. Draf hanya ditandai `'sent'` setelah seluruh rangkaian berhasil lengkap: unggah foto (ke `private-evidence/found/<uid>/` untuk temuan atau `public-item-photos/lost/<uid>/` untuk kehilangan) **dan** penyimpanan data di Supabase (lewat RPC atomik `create_found_report_with_secret` untuk temuan atau insert `reports` dengan `client_draft_id` untuk kehilangan). Jika respons sempat putus padahal server sudah menyimpan, percobaan ulang mengenali `client_draft_id` tanpa membuat laporan kedua.

---

## 5. Fitur Perangkat & Pencocokan Kandidat

* **Kamera & Kompresi (`media_service.dart`):** Mengambil foto via `image_picker`, mengompresi gambar (maks. lebar 1080px, kualitas ~75%, target < 1 MB) sebelum unggah ke Storage.
* **GPS + Fallback (`location_service.dart`):** Meminta izin lokasi via `geolocator` dengan batas waktu (*timeout* 8 detik). Jika izin ditolak, layanan mati, atau timeout, UI menampilkan pesan ramah dan langsung mengarahkan ke *dropdown* gedung/area kampus manual.
* **Pencocokan Kandidat Deterministik (Layar 09):** Memfilter temuan `published` dengan `category` yang sama dengan laporan kehilangan, lalu memberi skor prioritas (+2 jika `area_name` sama, +1 jika selisih `event_date` ≤ 3 hari) dan menampilkan label alasan kecocokan pada kartu.

---

## 6. Strategi Pengujian

1. **Automated Unit/Provider Tests (`flutter test`):**
   * Menggunakan *Fake Repository* per modul (cepat, tidak butuh jaringan) untuk menguji: validasi form & NIM, simpan/kirim ulang draf SQLite anti-duplikat, aturan skor kandidat Layar 09, dan transisi status klaim.
2. **Static Analysis:** `flutter analyze` harus 0 error/warning sebelum merge ke branch utama.
3. **Pengujian Manual di HP Nyata (3 Akun Demo Utama + Akun ke-4 untuk Uji Klaim Ganda):**
   * Uji mematikan WiFi di Layar 05 → tutup & buka aplikasi → kirim ulang dari Layar 06.
   * Uji izin GPS ditolak → fallback dropdown area manual.
   * Uji RLS dengan 2 akun mahasiswa berbeda (coba edit laporan milik akun lain / laporan sudah `received` di pos → ditolak).
   * Uji klaim ganda memakai **4 akun uji** (Mahasiswa A pemilik, Mahasiswa B penemu, Mahasiswa C pengaju klaim lain, Admin pos); video demo utama 5–6 menit tetap memakai 3 akun (A, B, Admin).
