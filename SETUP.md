# Mongxzsos - Cara menjalankan

## 1. Siapkan proyek Flutter
1. Hapus file `pubspec.lock` lama (kosong/rusak) kalau masih ada.
2. Taruh isi zip ini di folder proyek (folder `lib/`, `pubspec.yaml`, dst).
3. Kalau folder `android/` & `ios/` belum ada: `flutter create . --project-name mongxzsos --org com.mongxzsos`
4. `flutter pub get`

## 2. Firebase
1. Buat proyek di https://console.firebase.google.com
2. Authentication -> Sign-in method -> aktifkan **Google**.
3. Firestore Database -> Create database -> tempel isi `firestore.rules` di tab Rules -> Publish.
4. Storage -> Get started -> tempel `storage.rules` -> Publish.
   (Firebase Storage sekarang butuh paket Blaze/pay-as-you-go, ada kuota gratis.)
5. Hubungkan app: `dart pub global activate flutterfire_cli` lalu `flutterfire configure`
6. Android: tambahkan **SHA-1 & SHA-256** debug di Project settings -> app Android
   (`cd android && ./gradlew signingReport`), lalu unduh ulang `google-services.json`.
   Tanpa SHA-1, login Google akan gagal.

## 3. Android
`android/app/build.gradle(.kts)` -> `minSdk = 23` (atau lebih).

`android/app/src/main/AndroidManifest.xml` (di dalam `<manifest>`, sebelum `<application>`):
```xml
<uses-permission android:name="android.permission.INTERNET"/>
<uses-permission android:name="android.permission.RECORD_AUDIO"/>
<uses-permission android:name="android.permission.CAMERA"/>
```

## 4. iOS (`ios/Runner/Info.plist`)
```xml
<key>NSCameraUsageDescription</key><string>Untuk foto & video</string>
<key>NSMicrophoneUsageDescription</key><string>Untuk voice note & video</string>
<key>NSPhotoLibraryUsageDescription</key><string>Untuk memilih foto & video</string>
```
Tambahkan juga URL scheme `REVERSED_CLIENT_ID` dari GoogleService-Info.plist (syarat Google Sign-In iOS).

## 5. Jalankan
`flutter run`

Uji 2 akun: login Google di dua HP/emulator berbeda, isi nama + nomor WA masing-masing,
lalu di HP A tekan + -> Chat baru -> masukkan nomor WA HP B.
