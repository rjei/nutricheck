# NutriCheck

**NutriCheck** adalah aplikasi mobile berbasis Flutter untuk mendeteksi bahan tambahan pangan (aditif) pada produk makanan dan minuman kemasan serta memantau batas konsumsi harian (*Acceptable Daily Intake* / ADI) yang disesuaikan dengan kondisi kesehatan pengguna.

---

## Unduh Aplikasi (Android Release)

Versi rilis resmi aplikasi Android (`.apk`) dapat diunduh langsung melalui halaman **GitHub Releases**:

- **GitHub Releases:** [Unduh NutriCheck APK (Latest Release)](https://github.com/rjei/nutricheck/releases)

### Cara Instalasi di Perangkat Android
1. Buka tautan **GitHub Releases** di atas dan unduh file `.apk` pada rilis terbaru.
2. Buka file `.apk` yang telah diunduh dan izinkan instalasi dari sumber tidak dikenal (*Install unknown apps*) jika diminta oleh sistem Android.
3. Jalankan aplikasi **NutriCheck**, lalu masuk menggunakan akun Google atau daftar menggunakan Email & Kata Sandi.

---

## Tim Pengembang

| Nama Lengkap | NIM | Kontribusi & Fokus Modul |
| :--- | :--- | :--- |
| **Muhammad Rizki Muda** | 241401045 | Fitur Pemindaian Kamera/Galeri, Ekstraksi Teks OCR (Google ML Kit), & Pencocokan Dataset Bahan Aditif |
| **Phan Topik** | 241401054 | Pencarian & Filter Produk (Open Food Facts), Detail Produk & Evaluasi Risiko Personal, Riwayat & Favorit Firestore, serta AI Chat |
| **Richard Jonathan** | 241401093 | Autentikasi (Email & Google Sign-In), Health Survey, Home Dashboard (ADI Dinamis & Komponen Dominan), ProfileScreen, & Integrasi Rilis |

---

## Latar Belakang & Tujuan

Konsumen produk kemasan sering kesulitan memahami istilah kimia maupun kode *E-number* yang tercantum pada label komposisi, serta belum memiliki alat praktis untuk memantau akumulasi paparan zat aditif harian sesuai riwayat kesehatannya. **NutriCheck** hadir untuk menerjemahkan informasi komposisi kemasan menjadi indikator risiko yang mudah dipahami, personal, dan terukur.

---

## Fitur Utama

1. **Autentikasi & Survei Kondisi Kesehatan**
   - Mendukung registrasi dan login menggunakan **Email/Password** maupun **Google Sign-In** dengan proteksi rute otomatis.
   - Pengisian profil kesehatan (*Health Survey*) yang tersimpan di Cloud Firestore untuk menyesuaikan evaluasi risiko produk terhadap kondisi pengguna (seperti hipertensi, diabetes, atau sensitivitas bahan tertentu).
2. **Dashboard ADI Dinamis & Tren Toleransi**
   - Menghitung skor *Acceptable Daily Intake* (ADI) harian secara *real-time* berdasarkan riwayat pemindaian pengguna pada hari berjalan.
   - Menampilkan grafik tren toleransi konsumsi (7 hari & 30 hari) dan ringkasan **Komponen Dominan** (Natrium, Gula Bebas, dan Zat Aditif).
3. **Pemindaian Label Komposisi (On-Device OCR)**
   - Memindai teks komposisi (*ingredients*) langsung melalui kamera atau gambar dari galeri menggunakan **Google ML Kit Text Recognition**.
   - Mencocokkan hasil ekstraksi teks dengan dataset bahan aditif lokal (`assets/data/additives.json`) untuk mengidentifikasi bahan pengawet, pemanis, pewarna, maupun kode *E-number* secara otomatis.
4. **Pencarian Produk & Evaluasi Risiko Personal**
   - Pencarian produk kemasan terintegrasi dengan **Open Food Facts API** yang dilengkapi filter produk pasar Indonesia dan *local caching*.
   - Halaman detail produk menampilkan rincian nilai gizi, tingkat risiko tiap bahan aditif, serta peringatan khusus yang menyesuaikan profil kesehatan pengguna.
5. **Riwayat Pemindaian & Produk Favorit Real-Time**
   - Menyimpan seluruh riwayat hasil pemindaian dan produk favorit pengguna ke **Cloud Firestore** dengan pembaruan tampilan secara langsung (*stream*).
6. **Asisten Edukasi Gizi (AI Chat)**
   - Fitur konsultasi interaktif untuk membantu pengguna memahami kandungan bahan pangan dan rekomendasi konsumsi yang lebih aman.

---

## Teknologi yang Digunakan

- **Framework & Bahasa:** Flutter & Dart
- **Backend & Database:** Firebase Authentication, Cloud Firestore, Google Sign-In
- **Computer Vision / OCR:** Google ML Kit Text Recognition (`google_mlkit_text_recognition`)
- **Sumber Data Produk:** Open Food Facts REST API & Dataset Aditif Lokal (`JSON`)
- **Navigasi & Chart:** GoRouter & `fl_chart`

---

## Struktur Proyek

```text
nutricheck/
├── android/                  # Konfigurasi native Android & Firebase (google-services.json)
├── assets/
│   ├── data/
│   │   └── additives.json    # Dataset lokal bahan tambahan pangan & kode E-number
│   └── ...                   # Ikon, logo, dan aset antarmuka aplikasi
├── docs/
│   ├── additive_database.md  # Dokumentasi skema database aditif
│   └── auth_database.md      # Dokumentasi alur autentikasi & struktur Firestore
├── lib/
│   ├── constants/            # Palet warna, gaya tingkat risiko, dan konfigurasi rute
│   ├── data/
│   │   ├── datasources/      # Sumber data Open Food Facts, Auth, AI Chat, & cache lokal
│   │   ├── helpers/          # Filter relevansi produk makanan/minuman Indonesia
│   │   ├── models/           # Model entitas Produk, Aditif, Nutrisi, Analisis, & User
│   │   └── repositories/     # Abstraksi akses data produk, aditif, & autentikasi
│   ├── models/               # Model tampilan Dashboard ADI, Aktivitas, & Chat
│   ├── screens/              # Halaman utama (Home, Scan, Search, Detail, Activity, AI Chat, Profile, Auth)
│   ├── services/             # Layanan OCR, perhitungan ADI, riwayat scan, favorit, & auth
│   ├── widgets/              # Komponen UI reusable (kartu ADI, sheet hasil scan, filter, dll.)
│   └── main.dart             # Entry point aplikasi
├── test/                     # Unit test & widget test (repository, OCR, filter, & alur produk)
└── pubspec.yaml              # Daftar dependensi dan konfigurasi aset Flutter
```

---

## Cara Menjalankan Proyek Secara Lokal

1. **Clone repositori:**
   ```bash
   git clone https://github.com/rjei/nutricheck.git
   cd nutricheck
   ```
2. **Instal dependensi Flutter:**
   ```bash
   flutter pub get
   ```
3. **Jalankan pengujian (opsional):**
   ```bash
   flutter test
   ```
4. **Jalankan di perangkat / emulator atau build APK release:**
   ```bash
   flutter run
   # Atau untuk membangun file APK rilis:
   flutter build apk --release
   ```
   > **Catatan:** Pastikan file `android/app/google-services.json` tersedia dan sidik jari SHA-1 sertifikat penandatangan (*keystore*) perangkat telah terdaftar pada proyek Firebase Console.
