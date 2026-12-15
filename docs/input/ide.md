# Input Ide & Hasil Brainstorming — CampusLost

Dokumen ini mencatat konsep awal **CampusLost** beserta seluruh keputusan dan asumsi hasil sesi brainstorming sebelum penyusunan `docs/PRD.md` dan `docs/ARCHITECTURE.md` (alur Worksheet 11b Proyek UAS Pengembangan Aplikasi Mobile Undiksha).

---

## 1. Konsep Awal

**CampusLost** adalah aplikasi Android untuk melaporkan, mencari, memverifikasi klaim, dan mengembalikan barang hilang di lingkungan kampus. Versi UAS dibatasi pada **satu kampus, satu pos pengambilan, dua peran (`student` dan `admin`), dan 15 layar fungsional** di luar *splash screen* (3 layar utuh per anggota).

### Masalah yang Diangkat
Saat informasi kehilangan tersebar di berbagai grup chat, mahasiswa yang kehilangan barang dan penemu barang dapat sama-sama membuat pengumuman tanpa pernah saling menemukan. Saat ada yang mengaku sebagai pemilik, penemu atau petugas pos juga membutuhkan mekanisme verifikasi kepemilikan dan pencatatan serah terima yang rapi.

### Alur Utuh (6 Tahap)
1. **Mahasiswa kehilangan barang:** Mencari di katalog berdasarkan kategori, lokasi, dan tanggal; bila belum ada, membuat laporan kehilangan untuk memantau kandidat.
2. **Mahasiswa lain menemukan barang:** Mencatat jenis barang, waktu, lokasi (GPS / pilih gedung manual), foto, dan satu **ciri rahasia** (disimpan terpisah dari deskripsi publik). Bila sinyal terputus, laporan masuk ke draf lokal SQLite.
3. **Barang diterima di pos:** Penemu membawa barang fisik ke pos. Admin mencocokkan barang, memeriksa informasi/foto publik agar tidak membocorkan ciri rahasia, lalu menerbitkan temuan ke katalog.
4. **Pemilik menemukan kandidat:** Membuka katalog atau halaman kandidat laporan kehilangan yang memprioritaskan kecocokan kategori, area, dan tanggal.
5. **Pemilik mengajukan klaim:** Menyebutkan ciri rahasia dan/atau melampirkan bukti kepemilikan. Admin membandingkannya dengan catatan rahasia penemu lalu menyetujui, meminta tambahan bukti, atau menolak dengan alasan.
6. **Barang dikembalikan:** Klaim disetujui menampilkan petunjuk pengambilan & kode referensi. Saat pemilik datang, admin memeriksa identitas kampus, menyerahkan barang, dan mencatat waktu pengambilan sehingga barang keluar dari katalog aktif.

---

## 2. Pembagian 5 Modul (15 Layar Aktif)

| Modul | PIC | NIM | GitHub | Layar |
|---|---|---|---|---|
| 1 — Akun & Aktivitas Pengguna | Moch Rafael Firzallah | 2415051083 | `@TBD` | 01 Masuk, 02 Daftar Mahasiswa, 03 Aktivitas Saya (+ Tentang Tim) |
| 2 — Pembuatan Laporan & Draf | I Putu Agus Martha Jaya | 2415051097 | `@TBD` | 04 Lapor Kehilangan, 05 Lapor Temuan, 06 Draf Lokal SQLite |
| 3 — Pencarian & Pencocokan | Putu Evan Jagadish Satriana | 2415051069 | `@TBD` | 07 Katalog Temuan, 08 Detail Barang, 09 Kandidat untuk Laporan Saya |
| 4 — Klaim & Pengambilan | I Putu Anggara Rega Daffiary | 2415051020 | `@TBD` | 10 Ajukan Klaim, 11 Detail & Tindak Lanjut Klaim, 12 Pengambilan Saya |
| 5 — Operasional Petugas Pos | [Menyusul / TBD] | TBD | `@TBD` | 13 Penerimaan Barang, 14 Pemeriksaan Klaim, 15 Serah Terima |

> Catatan: Apabila anggota ke-5 belum terisi hingga tahap implementasi, Modul 5 tetap dipertahankan secara arsitektur dan dapat dibagi pengerjaannya di antara 4 anggota yang ada tanpa mengubah struktur folder.

---

## 3. Decision Log (Hasil Brainstorming)

| ID | Keputusan | Alternatif yang Dipertimbangkan | Alasan Dipilih |
|---|---|---|---|
| **D1** | **Aturan edit & klaim ketat berbasis status (RLS):** Laporan hanya bisa diubah/dihapus mahasiswa sebelum diterima pos; klaim hanya bisa ditambah bukti saat status *Perlu Bukti*; jika ditolak, mahasiswa tidak bisa klaim ulang barang yang sama. | Boleh klaim ulang 1x; atau terkunci penuh setelah kirim. | Mencegah *spam* klaim, menjaga integritas barang di pos, dan paling jelas saat demonstrasi RLS 2 akun di sidang. |
| **D2** | **Draf lokal SQLite mendukung kedua form (Layar 04 & 05)** + peringatan jika file foto lokal terhapus sebelum kirim + anti-duplikat via `client_draft_id`. | Khusus Lapor Temuan saja; atau tetap kirim tanpa foto jika file hilang. | Pengalaman *offline* konsisten di kedua form laporan dan mencegah data korup atau terkirim ganda. |
| **D3** | **Moderasi penuh Admin di Layar 13:** Admin dapat menyunting deskripsi publik, menyembunyikan foto penemu, atau mengunggah foto publik pengganti yang aman sebelum menerbitkan temuan. | Hanya sembunyikan foto; atau tolak laporan agar penemu unggah ulang. | Melindungi kerahasiaan ciri barang di katalog tanpa merepotkan penemu mengulang laporan. |
| **D4** | **Validasi registrasi (Layar 02):** NIM format angka & unik di database + email valid bebas domain + nama lengkap & fakultas/prodi, langsung aktif tanpa OTP email. | Wajib domain email kampus tertentu; atau wajib verifikasi OTP email. | Tetap memvalidasi identitas mahasiswa namun cepat dan aman saat demo 3 akun uji di sidang. |
| **D5** | **Explicit Non-Goals (Scope 7 hari):** GPS simpan koordinat + pilihan gedung manual (tanpa peta interaktif), notifikasi in-app di Aktivitas Saya (tanpa FCM), komunikasi lewat form tindak lanjut (tanpa live chat). | Tambah OpenStreetMap (`flutter_map`); atau `flutter_local_notifications`. | Menghindari *scope creep* (YAGNI) agar 15 layar selesai stabil sebelum deadline 19 Desember 2026. |
| **D6** | **Arsitektur *Feature-First* (5 folder = 5 modul)** + SQLite khusus draf + constraint & RPC PostgreSQL untuk transaksi atomik. | *Layer-First* global; atau *Full Offline-First* dua arah. | Minim konflik Git antar-anggota, mudah menegakkan aturan `AGENTS.md`, dan mudah dijelaskan saat *live edit* sidang tanpa AI. |

---

## 4. Asumsi & Explicit Non-Goals

### Asumsi Non-Fungsional
* **Performa:** Foto dikompresi di klien sebelum unggah (< 1 MB) agar cepat di jaringan kampus.
* **Skala:** 1 kampus, 1 pos pengambilan, data uji/demo skala puluhan–ratusan baris pada kuota gratis Supabase.
* **Keamanan & Privasi:** Tabel `report_private_details` dipisah dari `reports`; bucket Storage dipisah antara foto publik dan bukti klaim privat; seluruh konfigurasi Supabase dibaca lewat `--dart-define`.
* **Keandalan:** Draf SQLite memakai `client_draft_id` unik (*idempotent*) agar kirim ulang tidak pernah membuat duplikat.
* **Admin & About:** Akun admin disiapkan langsung di Supabase (*seeding*); informasi *About* (NIM, nama, pembagian layar) ditempatkan pada menu **Tentang Tim** di Layar 03.

### Explicit Non-Goals (Tidak Dibangun di Versi UAS)
* Peta interaktif (Google Maps / OpenStreetMap).
* *Push notification* eksternal (Firebase Cloud Messaging).
* *Live chat* real-time 1-on-1 antara mahasiswa dan admin.
* Multi-kampus atau multi-pos pengambilan.
* Pencocokan otomatis berbasis AI/ML (pencocokan Layar 09 memakai aturan deterministik: kategori + area + tanggal).
