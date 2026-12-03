# Setup Backup Otomatis ke Google Drive

Fitur backup otomatis butuh izin login Google. Karena itu aplikasi perlu
didaftarkan sekali di Google Cloud Console. Pendaftarannya gratis dan
memakan waktu sekitar 15 menit.

## 1. Ambil kode SHA-1 komputer ini

Jalankan di terminal (PowerShell):

```powershell
keytool -list -v -keystore "$env:USERPROFILE\.android\debug.keystore" -alias androiddebugkey -storepass android -keypass android
```

Salin baris **SHA1:** (contoh `AB:CD:12:...`).

> Kalau `keytool` tidak dikenal, pakai yang ada di Android Studio:
> `& "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" ...`

## 2. Buat proyek dan aktifkan Drive API

1. Buka <https://console.cloud.google.com/>, login, lalu **Select a project → New project** (misalnya `pos-pengepul`).
2. Menu **APIs & Services → Library**, cari **Google Drive API**, lalu klik **Enable**.

## 3. Layar persetujuan OAuth

1. **APIs & Services → OAuth consent screen** (atau **Google Auth Platform → Branding**).
2. Pilih tipe **External**, lalu isi nama aplikasi dan email.
3. Di bagian **Data access / Scopes**, tambahkan scope `.../auth/drive.appdata`.
4. Di bagian **Audience / Test users**, tambahkan **email Google yang dipakai di HP**.
   Selama status aplikasi masih *Testing*, hanya email yang terdaftar di sini yang bisa login.

## 4. Buat dua Client ID

Buka **APIs & Services → Credentials → Create credentials → OAuth client ID**:

1. **Android**
   - Package name: `com.example.pos_pengepul` (lihat `applicationId` di `android/app/build.gradle.kts`).
   - SHA-1: hasil langkah 1.
2. **Web application**
   - Nama bebas, kolom lain boleh dikosongkan.
   - Salin **Client ID**-nya (berakhiran `.apps.googleusercontent.com`).

## 5. Isi Client ID di aplikasi

Buka `lib/config.dart`, lalu isi Client ID **Web application** tadi:

```dart
const googleServerClientId = '1234567890-xxxx.apps.googleusercontent.com';
```

Lalu jalankan `flutter run` ke HP.

## 6. Pakai

**Profil → Backup & pulihkan → Hubungkan akun Google**, lalu pilih akun.

Setelah terhubung:
- Backup pertama langsung tersimpan.
- Berikutnya backup dibuat otomatis setiap selesai kirim ke pabrik dan sekali sehari saat aplikasi dibuka.
- Drive menyimpan 10 backup terakhir di folder khusus aplikasi. Folder ini tidak terlihat di tampilan Drive biasa.

**Pindah HP:** pasang aplikasi, buka **Backup & pulihkan**, ketuk **Pulihkan dari Drive (HP baru)**, login dengan akun yang sama, lalu pilih backup.

## Kalau gagal login

| Gejala | Penyebab umum |
|---|---|
| "Login Google gagal (clientConfigurationError)" | Client ID di `config.dart` bukan jenis *Web application*, atau Drive API belum diaktifkan |
| Langsung "dibatalkan" setelah memilih akun | SHA-1 atau package name di client Android tidak cocok, atau email belum didaftarkan sebagai *Test user* |
| Berhasil di satu komputer, gagal di komputer lain | Setiap komputer punya SHA-1 debug sendiri. Tambahkan SHA-1-nya sebagai client Android baru |
| Package `com.example...` ditolak | Ganti `applicationId` di `android/app/build.gradle.kts`, misalnya menjadi `id.kaduara.pospengepul`, lalu daftarkan ulang |
