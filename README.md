# Food Rescue Mobile

## Sustainable Food & Diet / Waste Management

## Kolaborator

1. 2506534245 - FIQHI DESKI ISMAIL
2. 2506593613 - NABILA OKTAVIA RAMADHANI
3. 2506539082 - EVAN ANDRIAN
4. 2506625470 - KAYSAN NAVID MUSYAFFA

## Deskripsi Aplikasi

Platform untuk meredistribusikan dua jenis _resource_ pangan sebelum menjadi _waste_.

1. Packaged Food Surplus, yaitu makanan siap konsumsi yang masih layak dan belum dikonsumsi seperti _rice box_, _snack box_, _bakery packs_, _catering portions_, dan _unopened event food_.
2. Compostable Food Waste, yaitu sisa pangan organik yang masih dapat dimanfaatkan untuk _composting_, BSF/_maggot_, _animal feed_ tertentu, atau _upcycling_.

User dapat membuat _supply listing_ untuk DONATE atau SELL, user lain dapat menemukan _supply_ atau membuat _request resource_ yang dibutuhkan, melakukan _reservation_, lalu mengatur _pickup_. Komunikasi lanjutan diarahkan ke platform pihak ke-3. Pembayaran dan negosiasi final dilakukan di luar platform.

Food Rescue Mobile dikembangkan menggunakan Flutter sebagai versi mobile dari situs web Food Rescue pada Proyek Tengah Semester. Aplikasi mobile terhubung dengan backend Django yang sama melalui web service Django REST Framework.

## Setup Lokal

Prasyarat: Git, Flutter **3.47.x**, dan Dart **3.13.7** atau versi yang sesuai dengan `environment.sdk` di `pubspec.yaml`. Untuk menjalankan di emulator Android, pasang Android Studio beserta Android SDK. Aktifkan USB debugging jika menggunakan perangkat fisik.

1. Clone repository dan masuk ke folder aplikasi Flutter. Jika repository sudah tersedia, langsung masuk ke folder tersebut.

   ```powershell
   git clone https://github.com/pbp-kelompok-b7/Food-Rescue-Mobile.git
   cd Food-Rescue-Mobile
   ```

2. Pastikan Flutter terpasang dan toolchain-nya sehat.

   ```powershell
   flutter --version
   flutter doctor
   ```

   Selesaikan item yang ditandai `flutter doctor` sebelum melanjutkan, terutama Android toolchain dan license (`flutter doctor --android-licenses`).

3. Install dependency sesuai lockfile.

   ```powershell
   flutter pub get
   ```

4. Siapkan target run: jalankan emulator Android dari Android Studio atau hubungkan perangkat fisik, lalu pastikan terdeteksi.

   ```powershell
   flutter devices
   ```

5. Jalankan aplikasi. Lihat [Konfigurasi API](#konfigurasi-api) untuk mengarahkan aplikasi ke backend.

   ```powershell
   flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1
   ```

Beranda dan menu dapat dibuka tanpa backend. Untuk login dan memuat data modul, jalankan backend Django pada port 8000 sesuai [README backend](https://github.com/pbp-kelompok-b7/Food-Rescue-Be#readme).

## Konfigurasi API

Aplikasi mengambil dan mengirim data melalui web service Django REST Framework di `/api/v1/`. Base URL dibaca dari `--dart-define` saat compile/run sehingga tidak ada URL yang di-hardcode dan setiap anggota dapat mengarahkan ke backend lokal atau PWS tanpa mengubah kode.

| Variable | Default | Penggunaan |
| --- | --- | --- |
| `API_BASE_URL` | Android: `http://10.0.2.2:8000/api/v1/`. Web: `http://localhost:8017/api/v1/`. | Base URL web service yang dipakai aplikasi. |

Pilih nilai `API_BASE_URL` sesuai target run:

| Target | Nilai `API_BASE_URL` |
| --- | --- |
| Emulator Android (akses `localhost` host) | `http://10.0.2.2:8000/api/v1` |
| iOS Simulator | `http://127.0.0.1:8000/api/v1` |
| Flutter Web di mesin yang sama | `http://localhost:8000/api/v1` jika Django berjalan pada port 8000 |
| Perangkat fisik satu jaringan dengan backend | `http://<IP-LAN-mesin-backend>:8000/api/v1` |
| Backend PWS (production) | `https://<domain-pws-kelompok>/api/v1` |

Contoh menjalankan dengan backend lokal dari emulator Android:

```powershell
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1
```

Emulator Android memetakan `10.0.2.2` ke `localhost` mesin host, jadi gunakan alamat tersebut, bukan `127.0.0.1`, saat backend berjalan di komputer yang sama. Jalankan backend Django terpisah pada port 8000 sesuai README backend. Untuk perangkat fisik, backend dan perangkat harus berada pada jaringan yang sama dan backend harus mengizinkan host/IP tersebut pada `DJANGO_ALLOWED_HOSTS`.

Autentikasi mengikuti session Django dari Proyek Tengah Semester; request mutasi menyertakan cookie session dan header CSRF sesuai kesepakatan dengan backend. Jangan menaruh secret, password, atau token di dalam kode aplikasi karena seluruh isi APK dapat dibongkar.

## Problem & Solution

_Packaged food surplus_ dan _compostable food waste_ sering tidak tersalurkan karena pemilik tidak mengetahui pihak yang dapat memanfaatkannya. Akibatnya, makanan layak konsumsi maupun sisa pangan yang masih berguna berakhir menjadi _waste_.

Food Rescue menyediakan _platform matching_ yang mempertemukan pihak yang memiliki _resource_ dengan pihak yang dapat memanfaatkannya melalui Supply Listing, Request Board, Reservation, dan Pickup. Listing dapat berupa DONATE atau SELL. Untuk SELL, harga ditentukan owner dan pembayaran dilakukan di luar platform.

## Daftar Modul

Setiap modul dikembangkan menjadi halaman-halaman Flutter yang terhubung dengan web service Django REST Framework.

### Module 1 — Supply Listing (ResourceListing)

User membuat dan mengelola resource yang dimiliki. Registered User dapat melakukan CRUD, sedangkan public hanya dapat browse/search/filter listing.

Data utama meliputi berikut.

- resource_type dengan pilihan PACKAGED_FOOD_SURPLUS atau COMPOSTABLE_FOOD_WASTE
- title, category, description
- quantity, unit
- mode dengan pilihan DONATE atau SELL
- price jika SELL
- condition
- suitable_for / intended_use dengan pilihan HUMAN_CONSUMPTION, COMPOSTING, BSF, ANIMAL_FEED, atau UPCYCLING sesuai resource
- pickup_location
- available_until/deadline
- storage notes, allergen notes, packaging status bila relevan
- status

### Module 2 — Request Board (ResourceRequest)

User membuat dan mengelola request resource yang sedang dicari/dibutuhkan. Modul ini memungkinkan user untuk browse active requests, search/filter request, dan provider dapat menawarkan resource terhadap request tertentu.

Data utama meliputi berikut.

- resource_type/category
- quantity_needed, unit
- location/area
- donate_only/max_price
- intended_use
- valid_until
- status

### Module 3 — Match/Reservation (Reservation)

Mengelola kesepakatan antara provider dan receiver. Reservation dapat dibuat ketika receiver claim Supply Listing, atau ketika provider menawarkan supply terhadap Resource Request.

Modul ini berfokus pada siapa mengambil resource apa, berapa quantity, harga yang disepakati, serta approval.

Data utama meliputi berikut.

- provider
- receiver
- listing/request
- quantity
- agreed_price jika ada
- status dengan pilihan PENDING, ACCEPTED, REJECTED, atau CANCELLED

Setelah reservation diterima, stock pada listing dapat diperbarui.

### Module 4 — Pickup & Fulfillment (Pickup)

Mengelola pelaksanaan pengambilan setelah reservation diterima. Modul ini berfokus pada kapan dan di mana handoff dilakukan serta apakah fulfillment berhasil.

Data utama meliputi berikut.

- reservation
- pickup_date
- pickup_time
- final pickup_location
- pickup instructions / notes
- status dengan pilihan SCHEDULED, COMPLETED, NO_SHOW, atau CANCELLED

Fitur mencakup reschedule pickup, update fulfillment status, dan opsi contact redirect ke pihak ke-3. Payment dan negosiasi final dilakukan di luar platform.

### Shared Foundation — Account & Authentication

Fondasi bersama ini menangani autentikasi dan otorisasi pengguna.

Cakupannya meliputi berikut.

- register, login, logout
- basic profile dan contact/WhatsApp number
- authentication
- ownership/authorization rules agar user hanya dapat mengelola data miliknya

### Core Flow

Supply Listing / Resource Request → Reservation → Pickup → Completed

## Pembagian Modul

Pembagian modul melanjutkan pembagian kerja pada Proyek Tengah Semester.

| Modul | Penanggung Jawab |
| --- | --- |
| Supply Listing | Fiqhi Deski Ismail |
| Request Board | Kaysan Navid Musyaffa |
| Match/Reservation | Evan Andrian |
| Pickup & Fulfillment | Nabila Oktavia Ramadhani |
| Shared Foundation — Account & Authentication | Fiqhi Deski Ismail |

Setiap anggota mengembangkan halaman Flutter dan integrasi web service untuk modulnya masing-masing.

## Alur Integrasi Data Mobile dan Situs Web

Aplikasi Flutter terhubung dengan backend Django dari Proyek Tengah Semester yang di-deploy di PWS melalui web service Django REST Framework.

1. User membuka halaman atau melakukan interaksi pada aplikasi Flutter.
2. Flutter mengirim HTTP request secara asinkron ke web service Django.
3. Backend memeriksa hak akses dan memproses permintaan dengan membaca atau memperbarui data pada database.
4. Backend mengembalikan respons dalam format JSON.
5. Flutter mengolah respons JSON dan menampilkan hasilnya pada aplikasi.

Aplikasi mobile dan situs web menggunakan database yang sama sehingga perubahan data melalui salah satu platform dapat ditampilkan pada platform lainnya. Autentikasi pengguna menggunakan session Django.

## Public API

OpenStreetMap/Nominatim digunakan untuk pencarian dan geocoding lokasi pada Supply Listing, Resource Request, dan Pickup.

Penggunaannya meliputi berikut.

- User mencari alamat/lokasi ketika membuat supply atau request.
- Nominatim mengubah pencarian lokasi menjadi data terstruktur seperti display name dan koordinat.
- Lokasi final pickup dapat dicari/dikonfirmasi dengan data lokasi tersebut.
- Data lokasi dari API dapat difilter berdasarkan area/kota sebelum dipilih atau ditampilkan.

Untuk scope saat ini, platform tidak menjanjikan nearest-listing search, radius search, route optimization, ETA, atau distance calculation.

## Peran Pengguna

### Potential Users

Penyedia Packaged Food Surplus meliputi event organizer, catering, bakery, restoran/kafe, hotel, kantin, dan komunitas/organisasi yang mengadakan acara.

Penyedia Compostable Food Waste meliputi kafe, restoran, juice shop, bakery, pasar, food-processing business, dan rumah tangga.

Receivers meliputi individu, komunitas/NGO, composter/composting community, urban farmer/community garden, BSF/maggot farm, peternak untuk jenis waste yang sesuai, dan upcycling business.

### User Roles

- **Guest** dapat browse Supply Listing dan Request Board yang tersedia.
- **Registered User** dapat bertindak sebagai provider maupun receiver tergantung aktivitasnya, membuat supply/request, melakukan reservation, dan mengatur pickup.
- **Admin** melakukan moderasi user, listing, request, reservation, dan pickup.

Peran provider dan receiver mengikuti aktivitas pengguna dan dapat dijalankan oleh akun Registered User yang sama.

## Desain Aplikasi

https://www.figma.com/design/IHKy4C88HVCrLH0B3wCbsU/Food-Rescue?node-id=0-1

## Tautan APK

Tautan APK akan ditambahkan setelah Checkpoint 1.

### Uji lokal Android dan Django

Jalankan Django dari repo backend dengan PostgreSQL dan database uji terpisah.
Untuk emulator Android, izinkan host `10.0.2.2` pada konfigurasi Django lokal.
Contoh untuk server lokal pada port 8017:

```powershell
flutter pub get
flutter analyze
flutter test --dart-define=LOCAL_DJANGO_TEST_URL=http://127.0.0.1:8017/api/v1/
flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:8017/api/v1/
```

Tes Django membuat akun dan listing sementara. Pakai database uji yang dapat
dibuang. Untuk mencoba Google Sign-In pada Android, daftarkan application ID dan
fingerprint signing Android di proyek OAuth, lalu tambahkan
`--dart-define=GOOGLE_SERVER_CLIENT_ID=<web-client-id>`. Gunakan client ID yang
sama di Django. Tanpa konfigurasi ini, aplikasi menyediakan autentikasi email.

### Uji lokal di Chrome

Jalankan Django/PostgreSQL lokal dengan `localhost` dalam
`DJANGO_ALLOWED_HOSTS`. Sertakan `http://localhost:5173` pada
`CORS_ALLOWED_ORIGINS` dan `CSRF_TRUSTED_ORIGINS`. Gunakan nama host
`localhost` untuk aplikasi dan API agar cookie session tetap berada pada
situs yang sama.

```powershell
flutter run -d chrome --web-hostname localhost --web-port 5173 --dart-define=API_BASE_URL=http://localhost:8018/api/v1/
```

Sesuaikan port API dengan proses Django lokal. Login email tersedia di Chrome
dan browser menyimpan cookie session.

## Struktur Proyek

```text
lib/
  main.dart            # Entry point aplikasi dan MaterialApp
  screens/
    home_page.dart         # Beranda dan menu navigasi antarmodul
    account_page.dart
    supply_listing_page.dart
    request_board_page.dart
    reservations/
    pickups/
android/               # Project host Android untuk build dan APK
pubspec.yaml           # Metadata, SDK constraint, dan dependency
```

Halaman modul tersedia di `lib/screens/` dan dapat dibuka dari menu hamburger pada header.

## Pemeriksaan & Build

```powershell
flutter analyze
flutter test
flutter build apk --release --dart-define=API_BASE_URL=https://<domain-pws-kelompok>/api/v1
```

`flutter analyze` menjalankan analisis statis sesuai `analysis_options.yaml`. `flutter test` menjalankan unit/widget test. `flutter build apk --release` menghasilkan APK di `build/app/outputs/flutter-apk/app-release.apk`. Gunakan nilai `API_BASE_URL` yang mengarah ke backend PWS untuk APK yang didistribusikan agar aplikasi terhubung ke data production, bukan backend lokal.

## Deployment APK

APK rilis diunggah sebagai Release di repository GitHub kelompok dan di platform Bitrise, sesuai ketentuan tugas. Build release memakai logo aplikasi kelompok. Saat build untuk distribusi, set `API_BASE_URL` ke domain PWS agar aplikasi yang dipasang pengguna langsung terhubung ke backend production.

## Scope & Safety Notes

### Scope

- Packaged Food Surplus yang masih layak konsumsi dan belum dikonsumsi, misalnya rice box, snack box, bakery packs, catering portions, dan unopened event food.
- Compostable Food Waste yang masih dapat dimanfaatkan, misalnya coffee grounds, fruit/vegetable scraps, eggshells, dan kategori organik lain yang sesuai.
- Donate/sell, request, reservation, local pickup, dan contact via WhatsApp.

### Safety/Platform Limitation

- Provider wajib mencantumkan condition, deadline/available-until, dan catatan penyimpanan bila relevan.
- Platform hanya memfasilitasi listing dan matching; platform tidak melakukan automatic food safety verification.
- Food waste untuk animal feed hanya boleh ditandai jika jenis resource memang sesuai; platform tidak menganggap semua food waste aman untuk pakan.

### Out of Scope

- payment gateway
- delivery/logistics
- AI/CV identification
- in-app chat/call
- route optimization
- pengolahan sampah
- automatic safety verification

## AI Disclosure

Dalam proses pengerjaan proyek ini, tim menggunakan bantuan AI sebagai alat pendukung untuk _brainstorming_ ide, penyusunan awal Product Requirements Document (PRD), perumusan _user flow_, serta penyusunan struktur modul aplikasi. AI juga digunakan untuk membantu mengevaluasi _scope_ fitur agar tetap sesuai dengan tema Sustainable Living dan kebutuhan tugas.

### Kaysan Navid Musyaffa — 2506625470

#### Overview

Dalam pengerjaan Food Rescue Mobile, saya menggunakan Codex sebagai alat bantu untuk mengembangkan modul Request Board di Flutter.

- Memberikan Technical Design & API Contract, dokumen alur modul, dan desain Figma sebagai acuan implementasi.
- Menggunakan Codex untuk membantu mengerjakan daftar request, pencarian dan filter, halaman detail, Request Saya, serta alur membuat, mengedit, menutup, dan mengarsipkan request.
- Menggunakan Codex untuk membantu mengintegrasikan alur penawaran resource dengan API Django yang sudah tersedia, termasuk validasi jumlah dan penanganan respons API.
- Menggunakan Codex untuk membantu menyesuaikan layout Request Board dengan versi mobile di Figma dan komponen bersama di aplikasi, serta menyelesaikan konflik pada pull request.

#### Strategi Prompting

- Membagi pengerjaan menjadi beberapa tahap agar perubahan bisa diperiksa sebelum dimasukkan ke commit.
- Menyertakan bagian desain yang relevan, screenshot aplikasi, dan pesan error terminal saat meminta perbaikan.
- Meminta Codex menggunakan kontrak API, struktur proyek, dan `ThemeData` yang sudah tersedia.
- Meminta pengujian ulang setelah revisi untuk memeriksa navigasi, validasi form, dan integrasi API.

#### Keterbatasan AI

- Layout awal masih mengikuti versi web dan beberapa bagian, terutama halaman Tawarkan Resource, perlu beberapa kali direvisi agar sesuai dengan desain mobile.
- Codex sempat mengusulkan penambahan judul dan deskripsi request yang tidak digunakan dalam kontrak API proyek.
- Beberapa perubahan sempat menyentuh modul di luar Request Board, sehingga ruang lingkup pengerjaan perlu ditegaskan kembali.
- Hasil analisis dan pengujian otomatis masih perlu dilengkapi dengan pengecekan langsung terhadap tampilan dan alur pengguna.

#### Perbaikan Manual

- Membandingkan tampilan di Chrome dengan frame mobile di Figma dan menunjukkan bagian yang perlu direvisi, seperti lebar konten, layout detail, dan form penawaran resource.
- Meninjau perubahan berdasarkan kontrak API dan tanggung jawab modul, lalu meminta revisi untuk perubahan di luar ruang lingkup Request Board.
- Memeriksa file yang akan dimasukkan ke setiap commit serta melakukan commit dan push secara manual.

Referensi log chat: https://chatgpt.com/s/cx_6b19485c9928819192f252a69de75641

### Evan Andrian — 2506539082

#### Overview

Dalam pengerjaan modul Match/Reservation di aplikasi mobile, saya menggunakan bantuan AI sebagai alat pendukung implementasi dan debugging.

- Membantu mengembangkan alur claim Supply Listing dan penawaran resource ke Resource Request, termasuk validasi jumlah dan data penawaran.
- Membantu mengembangkan halaman Reservasi Saya dengan filter peran, status, dan jenis pengajuan, serta halaman detail untuk meninjau dan mengelola reservasi.
- Membantu mengintegrasikan aplikasi Flutter dengan API Django untuk melihat, merevisi jumlah, menerima, menolak, dan membatalkan reservasi.
- Membantu menghubungkan reservasi yang diterima dengan penjadwalan pickup dan kontak WhatsApp pihak transaksi.

#### Strategi Prompting

- Memberikan API contract, struktur proyek Flutter, dan file terkait sebagai konteks agar implementasi mengikuti pola aplikasi.
- Membagi permintaan berdasarkan alur atau masalah tertentu, seperti validasi form, pemetaan respons API, dan penanganan error.
- Menyertakan hasil pengujian atau pesan error saat meminta bantuan debugging, lalu meminta pemeriksaan ulang setelah revisi.

#### Keterbatasan AI

- Saran AI perlu diperiksa terhadap API contract, terutama nama endpoint, isi request, hak akses tiap tindakan, dan penggunaan versi reservasi saat melakukan perubahan.
- Pengujian widget dengan service tiruan tidak dengan sendirinya membuktikan integrasi dengan backend atau perilaku aplikasi pada perangkat nyata.
- Validasi yang disarankan AI dapat belum mencakup aturan jumlah dan ketersediaan stok, sehingga perlu ditinjau sebelum digunakan.

#### Perbaikan Manual

- Menyesuaikan pemanggilan endpoint dan payload dengan kontrak API, termasuk bootstrap CSRF untuk request mutasi dan `expected_version` untuk revisi atau persetujuan reservasi.
- Meninjau validasi jumlah berdasarkan satuan dan stok, serta memastikan error dari API ditampilkan pada alur form dan detail.
- Memeriksa alur inbox, detail reservasi, tindakan accept/reject/cancel, serta navigasi ke pickup dan WhatsApp melalui pengujian widget dan peninjauan kode.

### Fiqhi Deski Ismail — 2506534245

#### Overview

Dalam pengerjaan Food Rescue Mobile, saya menggunakan Codex sebagai alat bantu untuk mengembangkan modul Supply Listing dan Shared Foundation, termasuk beranda, autentikasi, profil, dan dashboard.

- Memberikan repository web dan backend, pembagian modul, Technical Design & API Contract, serta desain Figma sebagai acuan implementasi aplikasi Flutter.
- Menggunakan Codex untuk membantu membuat layout, form, navigasi, model JSON, dan integrasi API Django pada alur daftar, detail, buat, edit, tutup, serta hapus atau arsipkan supply.
- Menggunakan Codex untuk membantu integrasi login email, Google Sign-In pada Android dan web, profil, dashboard, cookie session, dan CSRF. Implementasi Google Sign-In tetap memerlukan konfigurasi OAuth dan pengujian akun nyata.
- Menggunakan Codex untuk membantu meninjau integrasi antar modul, memperbaiki bug, menyelesaikan konflik Git, menyiapkan commit dan pull request, serta mengatur workflow pengujian dan rilis APK melalui GitHub Actions.
- Menggunakan Codex untuk membantu menyusun dan menjalankan tes otomatis serta pengujian lokal dengan dua akun, termasuk alur listing, klaim, penerimaan reservasi, penjadwalan pickup, dan konfirmasi penerimaan.

#### Strategi Prompting

- Menentukan tanggung jawab modul dan memberikan batasan pengerjaan, mulai dari latihan konsep Flutter sampai implementasi fitur proyek.
- Menyertakan screenshot Figma, hasil tampilan aplikasi, potongan kode, pesan error, dan hasil audit saat meminta penjelasan atau perbaikan.
- Meminta Codex memeriksa repository dan kontrak API yang sudah ada, melakukan pull sebelum perubahan, serta mempertahankan perubahan anggota lain saat menyelesaikan konflik.
- Memberikan koreksi ketika hasil layout, navigasi, atau ruang lingkup perubahan tidak sesuai, kemudian meminta revisi berdasarkan contoh yang lebih spesifik.
- Meminta verifikasi melalui analisis statis, tes otomatis, HTTP ke Django lokal, dan interaksi browser agar hasil tidak hanya dinilai dari kode yang berhasil dikompilasi.

#### Keterbatasan AI

- Codex sempat bekerja pada repository latihan yang bukan repository proyek, sehingga lokasi pengerjaan perlu ditegaskan kembali.
- Beberapa layout dan alur awal belum sesuai dengan desain mobile di Figma dan memerlukan beberapa kali koreksi melalui screenshot.
- Penambahan field judul dan deskripsi Request menimbulkan ketidaksesuaian dengan versi API yang digunakan dalam audit lain. Versi backend dan kontrak yang benar-benar dipakai perlu diperiksa, bukan hanya mengandalkan hasil tes pada backend lokal yang berbeda.
- Tes yang lulus pada alur normal belum mencakup seluruh kasus. Audit berikutnya masih menemukan masalah pada dialog tutup atau tolak, refresh halaman, serta nilai awal jadwal pickup dengan deadline pendek.
- Codex sempat menafsirkan larangan build Android untuk pengujian lokal sebagai perubahan workflow rilis menjadi manual. Tujuan pengujian lokal dan kebutuhan distribusi APK perlu dijelaskan secara terpisah.
- Pengujian UI sempat terhambat timeout layanan pencarian lokasi. Alur transaksi kemudian diuji memakai lokasi fixture pada database lokal, sehingga keberhasilan alur tersebut tidak membuktikan layanan lokasi eksternal maupun konfigurasi production sudah berjalan.

#### Perbaikan Manual

- Membandingkan hasil aplikasi dengan Figma dan menunjukkan bagian yang perlu direvisi, seperti panel intro, filter, kartu listing, tombol akun, dan tampilan untuk pengguna yang sudah login.
- Mengoreksi repository tujuan, pembagian tanggung jawab, platform pengujian, serta batasan commit, push, dan deployment selama pengerjaan.
- Meninjau hasil audit dan mempertanyakan kesimpulan pengujian yang terlalu luas, lalu meminta pemeriksaan ulang terhadap alur pengguna dan perbedaan versi backend.
- Memeriksa requirement tugas terkait APK dan GitHub Release, mengoreksi perubahan workflow, serta menjalankan workflow rilis dengan pilihan build dan publish yang sesuai.

Referensi log chat: https://chatgpt.com/share/6b19890f-fa30-83ec-8b54-fc24331b1c10

### Nabila Oktavia Ramadhani — 2506593613

#### Overview

Dalam pengerjaan Food Rescue Mobile, saya menggunakan Codex sebagai alat bantu untuk mengembangkan dan menyempurnakan modul Pickup & Fulfillment di Flutter. Codex membantu saya menerapkan desain ke halaman mobile, menghubungkan aplikasi dengan API Django, serta meninjau alur dan perubahan kode agar tetap sesuai dengan kebutuhan proyek.

#### Strategi Prompting

- Saya mengerjakan modul secara bertahap, mulai dari daftar dan detail pickup, lalu integrasi API dan alur penjadwalan.
- Saya memberikan konteks dari desain Figma dan halaman di Food Rescue versi website.
- Saat meminta perbaikan, saya menjelaskan perilaku yang diharapkan dan memberikan acuan ke direktori frontend versi website dan backend Django.
- Saya meminta perubahan mengikuti struktur proyek dan shared foundation, kemudian meninjau kembali alur dan perubahan kode sebelum menggabungkannya.

#### Keterbatasan AI

- Hasil awal masih perlu disesuaikan agar tampilan dan alur pickup konsisten dengan desain versi website dan Figma.
- Saran AI tidak selalu cukup memahami aturan bisnis pickup, seperti siapa yang boleh menjadwalkan, kapan jadwal harus dibuat, dan bagaimana batas waktu resource berlaku.
- Integrasi tanggal dan waktu perlu diperiksa dengan cermat karena aplikasi menampilkan waktu WIB, sedangkan data dari API menggunakan timestamp.

#### Perbaikan Manual

- Memeriksa kembali syarat penjadwalan agar hanya provider pada reservasi yang diterima dan masih berlaku yang dapat membuat pickup.
- Menyesuaikan validasi tanggal dan waktu supaya jadwal berada di masa depan dan sebelum batas waktu resource, serta memastikan tampilan dan pengiriman waktu mengikuti WIB.
- Meninjau payload dan data lokasi dari kesepakatan reservasi, lalu memperbaiki pesan untuk kondisi ketika akses, kontak, atau data yang diperlukan belum tersedia.
- Mengecek ulang navigasi dan tampilan daftar, detail, serta formulir terhadap desain aplikasi dan pola komponen yang sudah digunakan.

Referensi log chat:
- https://chatgpt.com/s/cx_6b1922426c6c8191994063e32fd7962f
- https://chatgpt.com/s/cx_6b198a9c5768819182847f0d58e48629
