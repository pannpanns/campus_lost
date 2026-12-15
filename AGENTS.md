# AGENTS.md — Aturan Kerja Agen AI & Tim CampusLost

Dokumen ini mengikat seluruh anggota tim dan agen AI (Antigravity, Cursor, GitHub Copilot, Claude, ChatGPT, Gemini) agar kode dari seluruh anggota tetap seragam, aman, dan sesuai alur **Worksheet 11b Proyek UAS Pengembangan Aplikasi Mobile Undiksha**.

---

## 1. Aturan Arsitektur & Penulisan Kode

1. **Wajib Pola `Screen → Provider → Repository`:**
   * File di `screens/` **dilarang** memanggil `SupabaseClient`, `sqflite`, atau HTTP client secara langsung.
   * `Screen` hanya merender UI, memvalidasi form, dan memanggil method pada `Provider` (`ChangeNotifier`).
   * `Provider` mengelola *state* (`isLoading`, `errorMessage`, data) dan memanggil `Repository`.
   * `Repository` menangani query Supabase, Storage, RPC, atau SQLite lokal.
2. **Batas Folder & File Fitur (*Feature-First*):**
   * Setiap anggota hanya boleh mengedit file/folder sesuai penugasannya di `docs/TASKS.md`:
     * Anggota 1 — Putu Evan Jagadish Satriana (`2415051069`): `lib/features/auth_activity/` + `lib/features/admin_ops/screens/handover_screen.dart` (dan method serah terima di `admin_ops`)
     * Anggota 2 — I Putu Agus Martha Jaya (`2415051097`): `lib/features/report_draft/` + `lib/features/admin_ops/screens/receive_items_screen.dart` (dan method penerimaan di `admin_ops`)
     * Anggota 3 — Moch Rafael Firzallah (`2415051083`): `lib/features/catalog_match/` + koordinasi `test/` (`T16`)
     * Anggota 4 — I Putu Anggara Rega Daffiary (`2415051020`): `lib/features/claim_pickup/` + `lib/features/admin_ops/screens/review_claims_screen.dart` (dan method pemeriksaan klaim di `admin_ops`)
   * **Dilarang mengubah folder/screen milik anggota lain** tanpa koordinasi eksplisit. Pada file bersama di `lib/features/admin_ops/providers/` atau `repositories/`, gunakan file terpisah per sub-fitur atau koordinasikan commit agar bebas konflik.
   * Perubahan pada `lib/core/` atau `docs/supabase_schema.sql` hanya dilakukan pada task `T00` atau atas kesepakatan tim.
3. **Satu Perintah = Satu ID Task (`docs/TASKS.md`):**
   * **Dilarang keras melakukan *one-shot prompt*** (misal: *"buatkan seluruh 15 layar sekaligus"*).
   * Setiap sesi pengerjaan harus merujuk ke 1 ID task spesifik (misal `T07 - Katalog Temuan`) dan diverifikasi sebelum lanjut ke task berikutnya.
4. **Standar Wajib Setiap Layar (15 Layar Aktif):**
   * Validasi input wajib melakukan `.trim()` (menolak string kosong atau spasi saja).
   * Wajib menangani 4 kondisi UI secara eksplisit: **Loading**, **Empty State**, **Error + tombol Coba Lagi**, dan **Success**.
   * Izin Kamera/GPS yang ditolak tidak boleh membuat aplikasi *crash*; GPS wajib memiliki *fallback* pilihan area/gedung manual.
5. **Keamanan & Rahasia:**
   * **Dilarang keras menulis URL Supabase, Anon Key, Service Role Key, token, atau password** secara *hardcode* di dalam kode sumber maupun dokumen log.
   * Seluruh konfigurasi Supabase wajib dibaca lewat `String.fromEnvironment('SUPABASE_URL')` dan `String.fromEnvironment('SUPABASE_ANON_KEY')` (`--dart-define`).
   * Aturan hak akses (kunci laporan temuan di pos & laporan kehilangan terkait klaim, akses ciri rahasia & `private-evidence`, penambahan bukti via RPC `submit_additional_claim_proof`, simpan temuan + rahasia via RPC `create_found_report_with_secret`, eksklusivitas klaim & serah terima admin) wajib ditegakkan oleh **Supabase RLS, Storage Policies & RPC**, bukan hanya menyembunyikan tombol di UI.
6. **Aturan Emas Pemahaman Kode (Sidang Tanpa AI):**
   * Jangan pernah meng-commit kode hasil AI yang belum dipahami. Sebelum commit, minta agen menjelaskan alur `Screen → Provider → Repository` pada kode yang dibuat dan lakukan uji langsung di HP/emulator.

---

## Aturan Wajib Pencatatan AI-Log (Otomatis oleh Agen)
Setiap kali selesai mengerjakan satu task, fitur, atau perbaikan bug:
1. Agen WAJIB otomatis menambahkan catatan baru (append, jangan hapus catatan lama)
   ke berkas docs/ai-log/<NIM_atau_Nama>.md.
2. Isi setiap catatan wajib singkat dan memuat:
   - Tanggal & ID Task (misal: 2026-12-10 | T03 - Form Laporan)
   - Prompt Asli: (salin persis perintah pengguna apa adanya, jangan diubah)
   - Tindakan Agen: (maks. 4 baris: ringkasan solusi & daftar file yang diubah)
   - Verifikasi Mahasiswa: [diisi mahasiswa setelah cek di HP & paham kodenya]
3. Dilarang menulis API key, token, atau password ke dalam ai-log.
