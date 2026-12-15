# CampusLost · Orbit 02

Desain final yang disetujui pada 15 Desember 2026 untuk aplikasi Android CampusLost. Gunakan page **CampusLost • Orbit 02** (ID 4049) di CampusLost-Android.figcraft. Abaikan versi Orbit pertama dan tema sebelumnya untuk pekerjaan UI.

## Cara membaca paket

1. Pilih nomor layar dari tabel. Buka PNG dan JSON nomor yang sama. Misalnya [katalog](orbit02/screens/07.png) dan [layout katalog](orbit02/layout/07.json).
2. Gunakan PNG sebagai acuan visual. File [tokens.json](orbit02/tokens.json) memuat nilai bersama. Setiap JSON layout mengurutkan layer dari belakang ke depan, dengan koordinat relatif terhadap frame. Teks contoh, jam sistem, indikator baterai dan gesture bar tidak perlu ditulis permanen.
3. [Manifest](orbit02/manifest.json) memetakan 33 frame, empat titik awal dan 110 area sentuh prototipe. Format bounds adalah x, y, lebar, tinggi. Target angka mengacu ke nomor frame. Target back kembali ke layar sebelumnya. Interaksi prototipe hanya memperagakan contoh alur.
4. Untuk data, validasi, hak akses dan perubahan status, ikuti PRD, ARCHITECTURE dan supabase_schema.sql proyek. Ikuti pembagian pekerjaan di TASKS dan AGENTS. Jika mockup melompati langkah, tetap validasi di aplikasi. Laporkan konflik yang memengaruhi implementasi.

## Identitas visual

- Gunakan Inter. Judul utama 24–32 tebal, judul bagian 18–20 tebal, isi 14–16, label 13 semibold, keterangan 12–13. Ukuran dan bobot spesifik tersedia di layout per layar.
- Latar #F5F7FC, kartu putih, teks utama #12192E, teks sekunder #606B83. Gunakan #204EFF untuk aksi utama dan #E7EFFF untuk pilihan aktif. Navy #111B39 menandai area petugas atau informasi penting.
- Oranye #FF9366 dan kuning #FFD355 menjadi aksen ilustrasi. Gunakan merah #AE3333 untuk penolakan. Status harus terbaca melalui teks. Pertahankan warna solid, ruang kosong dan kartu tanpa bayangan tebal. Hindari hijau, gradien dekoratif dan emoji pengganti ikon.
- Pakai [maskot transparan](orbit02/assets/mascot.png), [logo](orbit02/assets/logo.png), [logo dengan teks](orbit02/assets/wordmark.png) dan [ilustrasi masuk](orbit02/assets/hero.png) sesuai referensi. Aset ini diekspor 3×. Tampilkan sesuai ukuran logis. Foto demo hanya untuk pengujian. Gunakan foto publik yang sudah diperiksa untuk pengguna lain.

## Komponen Flutter

Frame acuan 390 × 844. Pada lebar 390, satu unit desain mengikuti satu logical pixel. Gunakan SafeArea, Padding, Row, Column, Expanded dan area gulir. Terapkan margin luar 20 dan lebar isi fleksibel sebesar lebar tersedia dikurangi 40. Koordinat y mencakup status bar contoh. Hindari menghitung inset sistem dua kali. Pertahankan rasio foto dengan BoxFit.cover.

| Komponen | Spesifikasi dan perilaku |
|---|---|
| OrbitButton | Tinggi minimum 52, radius 26, lebar isi penuh, teks 15 semibold. Aksi primer biru dengan teks putih. Selama mengirim, tampilkan proses dan cegah ketukan ganda. |
| OrbitField | Label di atas, bidang putih tinggi minimum 50, radius 16, padding horizontal 16, isi 15 medium. Kesalahan tampil di bawah bidang tanpa menghapus input. |
| OrbitTabs | Wadah #E7EBF5 tinggi 46 radius 23. Pilihan putih berjarak 4 dari tepi, radius 19. Dua bagian sama lebar. |
| OrbitCard | Radius 18–24 sesuai layar. Gunakan judul dan lokasi yang bisa membungkus ketika teks diperbesar. Foto yang disembunyikan diganti ikon kategori. |
| OrbitStudentNav | Katalog, Lapor, Aktivitas. Tombol tambah biru diameter 54 dengan lingkar luar 66 terangkat di tengah. Pertahankan ruang di bawah daftar agar konten terakhir bisa disentuh. |
| OrbitAdminNav | Penerimaan, Klaim, Serah terima. Ikon aktif di atas latar biru muda. Gunakan tiga slot setara. |
| OrbitStaffHeader | Berlaku untuk 13, 14, 15, 19, 25. Lihat spesifikasi khusus di bawah. |

### Header petugas yang disetujui

![Contoh header petugas](orbit02/screens/13.png)

Pada frame 390 × 844, batas header adalah **x 20, y 44, lebar 350, tinggi 108, radius 26**. Tepi kanan berhenti di x 370, segaris dengan kartu dan tab. Jarak atas setelah area sistem contoh 34 adalah 10. Isi kiri memiliki padding sekitar 20. Label Petugas pos 13 medium disertai ikon perisai kuning. Judul 24 bold putih. Lingkar profil biru diameter 42 berada di x 308, y 74 dengan jarak kanan 20 di dalam header. Gunakan satu komponen bersama. Pada perangkat sempit, beri judul ruang membungkus dan izinkan tinggi bertambah. Jangan merentangkan header sampai tepi layar.

## Peta 15 layar fungsional

Nomor 16–33 menunjukkan tampilan tambahan dari alur yang sama. Pakai ulang widget detail, formulir, tab dan dialog. Penamaan komponen dalam panduan ini adalah usulan untuk implementasi.

| Layar | Tampilan dan tindakan | Variasi |
|---|---|---|
| [01 Masuk](orbit02/screens/01.png) | Logo, ilustrasi, email, kata sandi. Setelah login, baca profiles.role. Mahasiswa ke 07, petugas ke 19. | Tautan daftar ke 02 |
| [02 Daftar](orbit02/screens/02.png) | Nama, NIM numerik unik, fakultas, prodi, email valid bebas domain, kata sandi. Buat akun mahasiswa saja, tanpa OTP untuk demo. | Kesalahan NIM atau email ditunjukkan di bidang terkait |
| [03 Aktivitas](orbit02/screens/03.png) | Tab laporan dan klaim, pembaruan status dalam aplikasi. Buka detail berdasarkan ID. | [17 Laporan](orbit02/screens/17.png), [21 Tim](orbit02/screens/21.png) |
| [04 Kehilangan](orbit02/screens/04.png) | Foto opsional, nama, kategori, tanggal, lokasi terakhir dan deskripsi. Kirim atau simpan draf. | [16 Pilih laporan](orbit02/screens/16.png) |
| [05 Temuan](orbit02/screens/05.png) | Foto wajib, waktu dan area temuan, deskripsi publik, ciri rahasia terpisah. Setelah kirim, arahkan penemu ke pos. | [20 Terkirim](orbit02/screens/20.png) |
| [06 Draf lokal](orbit02/screens/06.png) | Buka, ubah, hapus dan kirim ulang draf akun aktif. Pertahankan data jika koneksi gagal. | [32 Foto hilang](orbit02/screens/32.png) |
| [07 Katalog](orbit02/screens/07.png) | Identitas aplikasi, kartu maskot, pencarian, filter dan foto temuan published. Buat laporan menuju 04, tombol tambah menuju 16. | [22 Filter](orbit02/screens/22.png), [33 Kosong](orbit02/screens/33.png) |
| [08 Detail barang](orbit02/screens/08.png) | Foto besar, panel putih membulat, status, area, tanggal, deskripsi publik dan aksi klaim. | [28 Earbuds](orbit02/screens/28.png), [29 Tumbler](orbit02/screens/29.png) |
| [09 Kandidat](orbit02/screens/09.png) | Pilih laporan kehilangan sendiri. Urutkan berdasarkan kategori, area dan tanggal. Jelaskan alasan kecocokan, buka 08 untuk barang terpilih. | Akses dari 17 |
| [10 Ajukan klaim](orbit02/screens/10.png) | Tautan laporan opsional, ciri milik pengaju dan bukti privat opsional. | [30 Earbuds](orbit02/screens/30.png), [31 Tumbler](orbit02/screens/31.png) |
| [11 Detail klaim](orbit02/screens/11.png) | Tampilkan status, jawaban awal dan catatan petugas. Buka isian susulan hanya saat diminta. | [23 Menunggu](orbit02/screens/23.png) |
| [12 Pengambilan](orbit02/screens/12.png) | Tiket kode, pos, jam layanan dan instruksi membawa KTM. Setelah serah terima tampilkan waktu dan petugas. | [18 Bukti](orbit02/screens/18.png) |
| [13 Penerimaan](orbit02/screens/13.png) | Periksa barang, terima fisik, sunting deskripsi, sembunyikan atau ganti foto publik, lalu terbitkan. | [19 Menunggu](orbit02/screens/19.png), [26 Tolak](orbit02/screens/26.png) |
| [14 Pemeriksaan](orbit02/screens/14.png) | Bandingkan ciri penemu dan jawaban pengaju. Lihat bukti privat, minta tambahan, setujui atau tolak dengan alasan. | [24 Setujui](orbit02/screens/24.png), [26 Tolak](orbit02/screens/26.png), [27 Bukti](orbit02/screens/27.png) |
| [15 Serah terima](orbit02/screens/15.png) | Cari kode, periksa nama dan NIM terhadap KTM, konfirmasi, buka riwayat. | [25 Riwayat](orbit02/screens/25.png) |

## Aturan yang tidak terlihat di gambar

- Gunakan Screen → Provider (ChangeNotifier) → Repository. UI merender state dan memanggil provider. Repositori menangani Supabase, Storage, RPC dan SQLite. Terapkan otorisasi pada RLS, Storage Policies dan RPC.
- Temuan mengikuti pending_pos → received → published. Penemu hanya dapat mengedit atau menghapus saat pending_pos. Kehilangan bisa diubah atau dihapus hanya oleh pemilik saat open dan belum pernah ditautkan ke klaim.
- Kedua formulir mendukung GPS dan area manual, draf offline per user_id serta client_draft_id unik. Kompres foto di bawah 1 MB. Jika foto temuan hilang, minta pengganti sebelum kirim. Kehilangan boleh lanjut tanpa foto. Simpan temuan dan ciri rahasia lewat create_found_report_with_secret. Hapus draf hanya setelah seluruh proses berhasil.
- Satu mahasiswa boleh mengklaim setiap barang sekali. Klaim ditolak tetap menampilkan alasan dan tidak bisa diulang. Hanya tautkan laporan kehilangan open milik sendiri. Rahasia penemu dan bukti private-evidence tidak boleh muncul di katalog atau log.
- Klaim pending dapat masuk need_more_proof sekali melalui request_more_claim_proof. Kirim tambahan sekali lewat submit_additional_claim_proof, pertahankan jawaban asli, lalu kembali ke pending. Hanya satu klaim bisa approved. Klaim pesaing yang menunggu otomatis ditolak.
- Setelah persetujuan tampilkan kode pengambilan. Serah terima atomik mengubah klaim menjadi completed, temuan menjadi handed_over dan kehilangan terkait menjadi resolved. Segarkan katalog dan aktivitas. Jangan membuka halaman mahasiswa dari akun admin hanya karena ada tautan lintas peran di prototipe.
- Anggap status pada baris demo sebagai contoh waktu berbeda. Dalam aplikasi tampilkan data akun aktif. Pencarian memfilter data nyata. Hasil kosong hanya muncul bila tidak ada kecocokan. Di luar cakupan UAS ada peta interaktif, FCM, live chat, multi-pos dan pencocokan ML.

## Pemeriksaan hasil

1. Bandingkan tangkapan layar implementasi dengan PNG pada lebar 390, lalu uji lebar 360 dan 412, teks besar, keyboard dan navigasi sistem. Target sentuh minimal 48 × 48. Pastikan tidak ada overflow.
2. Uji data kosong, loading, kegagalan jaringan, izin kamera/GPS ditolak, foto hilang dan ganti akun. Cegah pengiriman ganda dan tampilkan cara mencoba lagi.
3. Uji tiga akun terpisah. A melaporkan kehilangan, B menyerahkan temuan, petugas menerima dan menerbitkan. A membuka kandidat lalu mengklaim. Petugas memeriksa, menyetujui dan menyerahkan. A melihat bukti. Pastikan barang tidak lagi tampil di katalog.
4. Jalankan flutter analyze dan flutter test saat proyek Flutter tersedia. Catat perbedaan visual serta pengujian yang belum dijalankan.
