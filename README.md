# CampusLost

Aplikasi Android (Flutter + Provider + Supabase + SQLite) untuk melaporkan, mencari, memverifikasi kepemilikan melalui ciri rahasia, dan mencatat pengembalian barang hilang di lingkungan kampus.

Disusun untuk **Proyek UAS Pengembangan Aplikasi Mobile — Universitas Pendidikan Ganesha (Undiksha)** (Deadline: **19 Desember 2026**).

---

## Anggota Tim

| No | Nama | NIM | GitHub | Modul & Layar |
|---|---|---|---|---|
| 1 | Putu Evan Jagadish Satriana | 2415051069 | `@pannpanns` | Modul 1 — Akun & Aktivitas (Layar 01–03) + Admin Layar 15 |
| 2 | I Putu Agus Martha Jaya | 2415051097 | `@agusmarthajaya-lab` | Modul 2 — Laporan & Draf SQLite (Layar 04–06) + Admin Layar 13 |
| 3 | Moch Rafael Firzallah | 2415051083 | `@rafaelfirzallah-30` | Modul 3 — Katalog & Pencocokan (Layar 07–09) + Koordinator `T16` |
| 4 | I Putu Anggara Rega Daffiary | 2415051020 | `@anggara-oss` | Modul 4 — Klaim & Pengambilan (Layar 10–12) + Admin Layar 14 |

---

## Dokumen AIDLC (Worksheet 11b)

* [Input Ide & Decision Log](docs/input/ide.md)
* [Product Requirements Document (PRD)](docs/PRD.md)
* [Aturan Agen AI & Tim (AGENTS.md)](AGENTS.md)
* [Arsitektur Teknis (ARCHITECTURE.md)](docs/ARCHITECTURE.md)
* [Skema Database, RLS & RPC Supabase](docs/supabase_schema.sql)
* [Breakdown Tugas (TASKS.md)](docs/TASKS.md)
---

## Menjalankan & Membuild Aplikasi (Tanpa Hardcode Secret)

Seluruh kredensial Supabase wajib disuntikkan lewat `--dart-define`:

```bash
# Jalankan di perangkat/emulator
flutter run \
  --dart-define=SUPABASE_URL=https://<project-ref>.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=<your-anon-key>

# Build APK rilis untuk GitHub Releases
flutter build apk --release \
  --dart-define=SUPABASE_URL=https://<project-ref>.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=<your-anon-key>
```

## Pengujian

```bash
flutter analyze
flutter test
```
