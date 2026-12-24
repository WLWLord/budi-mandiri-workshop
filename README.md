# BM Workshop — Capstone Staging (v0.1.0)

Aplikasi operasional Bengkel Ban Budi Mandiri untuk BM1, BM2, dan BM3. Ini adalah **source code tahap awal untuk uji coba**, bukan sistem produksi. Layout mengacu pada prototype Google Stitch yang diperiksa: Beranda, Sales (daftar dan Input Penjualan), Inventory, Daftar Harga Jual, Menu & Pengaturan. Login dan sebagian halaman operasional merupakan rancangan lanjutan dengan gaya yang sama, bukan salinan pixel-perfect. Logo sementara menggunakan huruf BM karena logo gambar belum diperoleh.

## Stack

- Flutter Web (Dart), layout mobile-first, web manifest. Target mobile native dan dukungan offline belum diuji.
- Go REST API (satu modular monolith: auth, sales, inventory, reporting, reminder).
- PostgreSQL: Neon sebagai staging, Amazon RDS PostgreSQL sebagai target produksi.
- Satu project Vercel: static Flutter + Go Function di `api/index.go`.
- GitHub Actions untuk lint, build, unit test, dan pengujian API dengan PostgreSQL 16.
- Native Go entrypoint juga tersedia untuk migrasi ke EC2, tanpa mengganti modul bisnis.

## Struktur

```
api/index.go           Adapter Vercel
cmd/server/           Native Go server (EC2/local)
cmd/create-user/      Pembuatan akun dengan password hash bcrypt
internal/app/         Auth, transaksi, stok, laporan, PDF, reminder
migrations/           SQL schema + data dummy
frontend/             Flutter Web (UI/UX)
scripts/              Build Flutter + smoke test API
.github/workflows/    CI
vercel.json           Routing + build configuration
docs/                 Mapping data dan setup tambahan
```

## Fitur tahap awal

- Login, session HttpOnly/SameSite, role staff/owner, cabang server-side.
- Staff BM1–BM3 membuat transaksi pada cabang masing-masing; owner monitoring semua atau memilih cabang.
- Semua staff dapat memeriksa jumlah stok lintas cabang.
- Server menghitung harga dari master barang, diskon dan sisa pembayaran; PostgreSQL transaction mengurangi stok atomik; tidak ada stok negatif.
- Penerimaan barang wajib PO sesuai cabang/item, qty tidak melebihi saldo PO, nomor surat jalan tidak boleh duplikat.
- Return mengurangi stok, dilengkapi pemasok/no referensi/catatan.
- PDF SPK dan laporan penjualan harian dibuat on-demand dari backend untuk cetak; file belum disimpan ke Vercel Blob.
- Smart Service Reminder memilih transaksi ganti oli **terakhir per plat di seluruh cabang**, lalu menambahkan 6 bulan kalender. Dry-run hanya mencatat job bagi nomor dengan persetujuan. Tidak mengirim WA asli.

**Belum lengkap:** integrasi Meta WhatsApp Business API, penyimpanan privat Vercel Blob, auto backup lintas platform, impor data nyata, pengelolaan master/PO lengkap, pembayaran cicilan dan split payment, dashboard margin/komisi lanjutan, integrasi hardware printer Bluetooth, sinkronisasi offline, serta nomor SPK final sesuai format bisnis. Pelaporan awal menggunakan nominal IDR bilangan bulat, kategori layanan sederhana, dan PDF teks standar (karakter non-ASCII diganti '?' sementara). Tidak ada invoice PDF sebagaimana keputusan bisnis. Tidak menyertakan data customer, nomor telepon, password, atau file asli AppSheet.

## 1. Jalankan lokal (sebelum push)

Pasang Git, Go 1.23+, Flutter 3.35.7 stable, PostgreSQL client (psql). Gunakan terminal dari root project. Jangan menyimpan password atau database URL di repo. Jika ada database lama, buat database TEST terpisah, jangan jalankan migration di produksi.

Buat database postgres kosong. Di Bash, masukkan connection string yang sesuai (untuk Neon, gunakan TLS). Contoh konfigurasi lokal saja:

```bash
export DATABASE_URL='postgresql://user:password@localhost:5432/bm_test?sslmode=disable'
export APP_COOKIE_INSECURE=true
psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f migrations/001_schema.sql
psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f migrations/002_demo.sql
go mod tidy
go test ./...
go vet ./...
```

Jalankan migration hanya sekali pada database kosong. Untuk setiap user, gunakan password unik minimal 12 karakter. Misalnya:

```bash
read -rs -p "Password test BM1: " NEW_USER_PASSWORD; echo
export NEW_USER_PASSWORD
go run ./cmd/create-user -username admin-bm1 -name "Admin BM1" -branch BM1
unset NEW_USER_PASSWORD
```

Ulangi proses dengan admin-bm2/BM2, admin-bm3/BM3. Untuk owner:

```bash
read -rs -p "Password test Owner: " NEW_USER_PASSWORD; echo
export NEW_USER_PASSWORD
go run ./cmd/create-user -username owner-bm -name "Owner" -role owner
unset NEW_USER_PASSWORD
```

Akun tidak tersedia sampai dibuat. Jangan menggunakan password default/shared.

```bash
cd frontend
flutter pub get
flutter analyze --no-fatal-infos --no-fatal-warnings
flutter test
flutter build web --release
cd ..
go run ./cmd/server
```

Buka http://localhost:8080. Native Go melayani static Flutter dan API dari satu origin. Cookie insecure hanya untuk localhost. Jangan aktifkan `APP_COOKIE_INSECURE` di Vercel.

## 2. Push ke GitHub

Buat **private repository** misalnya `budi-mandiri-workshop`. Pastikan .gitignore aktif dan tidak ada file .env, workbook AppSheet, credential, atau data nyata. Commit go.sum hasil go mod tidy dan pubspec.lock hasil flutter pub get.

```bash
git init -b main
git add .
git commit -m "Initial BM Workshop staging"
git remote add origin https://github.com/USERNAME/budi-mandiri-workshop.git
git push -u origin main
```

Lihat tab Actions dan pastikan semua job (backend, frontend, integration) lulus. Workflow integration membuat PostgreSQL sementara dan akun test secara otomatis, tanpa memakai data staging asli.

## 3. Neon PostgreSQL staging

1. Buat project baru pada akun Neon dan pilih region yang tersedia paling dekat dengan deployment.
2. Buat database khusus uji coba.
3. Salin connection string database yang memerlukan TLS ke pengaturan lokal (jangan share atau commit).
4. Jalankan `001_schema.sql` dan `002_demo.sql` dari SQL Editor atau psql.
5. Buat akun BM1, BM2, BM3 dan owner dengan cmd/create-user melalui terminal lokal yang telah diberikan DATABASE_URL.
6. Gunakan kredensial staging terpisah dan scope minimum. Untuk produksi buat role runtime terpisah dari role migration/admin dengan least privilege dan lakukan audit permissions.

## 4. Vercel

1. Login ke Vercel. Import repository GitHub (hanya repo BM Workshop; jangan semua repository).
2. Framework preset: Other. Project root: root repository. Konfigurasi build/output sudah di `vercel.json`. Build script mengambil Flutter SDK resmi yang dipatok pada 3.35.7 jika belum tersedia.
3. Tambahkan Environment Variable server-only `DATABASE_URL` dari Neon. Jangan memakai prefix publik, jangan memasukkan ke Flutter, dan jangan set APP_COOKIE_INSECURE.
4. Deploy projek staging. Gunakan HTTPS bawaan. Login diperlukan untuk melihat halaman operasional.
5. Periksa `/api/health` (hanya liveness; koneksi DB dibuktikan oleh login dan fitur). Cek Function Logs dan Build Logs. Go runtime Vercel beta: perbaiki ketidaksesuaian build bila ada sebelum melakukan demo.
6. Tes satu transaksi setiap cabang dan owner. Jangan mengimpor data nyata sebelum review keamanan, kebijakan provider, dan persetujuan bengkel.
7. Vercel dapat menjalankan deployment otomatis dari GitHub. Atur deployment protection/approval dan gunakan preview environment untuk perubahan sebelum staging utama.

Hobby ditujukan untuk personal/nonkomersial; gunakan hanya demo akademik dengan data dummy jika sesuai ketentuan, bukan untuk kegiatan bisnis bengkel.

### Reminder terjadwal (opsional, setelah uji)

`docs/cron-staging.json` merupakan contoh konfigurasi lama Vercel Cron Jobs (harian 01:00 UTC = 08:00 WIB). Vercel Schedules adalah alternatif yang lebih baru; cek plan dan dokumentasi. Tambahkan jadwal setelah API dry-run lulus, buat CRON_SECRET acak minimal 24 karakter di server-only environment, dan gunakan bearer token itu untuk endpoint /api/reminder-dryrun. Jangan enable WA asli sebelum konfigurasi Meta, template, persetujuan pelanggan, status, deduplikasi, dan retry diuji. Scheduler saat ini sengaja belum diaktifkan.

## 5. Kriteria penerimaan

- Login BM1 hanya dapat menjual/melihat transaksi BM1; percobaan akses BM2 dari BM1 ditolak.
- Staf semua cabang dapat membaca stok BM1, BM2, BM3, tanpa memilih konteks transaksi manual.
- Owner membaca semua cabang dan tidak dapat membuat transaksi atau mengubah stok.
- Penjualan dengan stok cukup mengurangi stok tepat satu kali; pengiriman ulang request key tidak mengurangi lagi; oversell ditolak dan seluruh transaction rollback.
- No PO salah/beda cabang, qty melebihi balance, surat jalan duplikat ditolak.
- Return dengan stok tidak cukup ditolak.
- SPK PDF dan report PDF dapat dibuka dan dicetak.
- Reminder mengabaikan transaksi lama jika plat yang sama memiliki ganti oli lebih baru di cabang lain; data yang belum opt-in tidak dimasukkan ke simulasi pengiriman.
- Respons API tanpa login 401, akses cabang salah 403; password tidak dikirim ke Flutter atau repository.
- Lulus GitHub Actions, cek log deployment, baru gunakan link staging untuk presentasi.

## 6. Migrasi ke AWS

Flutter build dapat dilayani Nginx, `cmd/server` atau adapter Go REST berjalan native systemd di EC2, skema SQL diimpor ke RDS PostgreSQL private; konfigurasi storage adapter Vercel Blob nantinya dapat diganti menjadi Amazon S3 dan scheduler menjadi cron di EC2. Tetap Modular Monolith; tidak perlu microservices.

## Status verifikasi paket ini

File JSON, YAML, shell syntax, dan pemeriksaan struktur kurung source telah divalidasi statis. Lingkungan pembuat paket tidak memiliki Go compiler, Flutter SDK, atau server PostgreSQL. Oleh karena itu compile, test runtime, render UI, integrasi database, provisioning GitHub/Neon, dan deploy Vercel **belum dilakukan**. Jalankan CI dan uji staging sebelum menganggap aplikasi berhasil berjalan.
