# Fitur Utang & Piutang + Baca Struk dengan AI

Penanggung jawab: Andika Fauzan Sunarko (D121241091)

## 1. Utang & Piutang (bayar lunas atau sebagian)

- Utang dihitung ke **penalang** (pembuat tagihan / yang bayar dulu). Setiap tagihan baru menambah utang anggota sesuai item yang ditugaskan.
- Menu: **Detail Grup → kartu "Utang & Piutang"**, atau tombol **Bayar** di Detail Tagihan.
- **Utangku:** total utang ke tiap penalang, rincian tagihan, riwayat pembayaran, lalu tombol **Bayar (Lunas / Sebagian)**.
- **Piutangku:** total piutang per anggota, tombol **Terima / Tolak** untuk pembayaran masuk, dan **Ingatkan Total Utang**.
- Pembayaran yang diterima dialokasikan otomatis ke **tagihan paling lama dulu (FIFO)**. Status tiap tagihan menjadi Lunas atau "Sisa Rp…".
- Notifikasi:
  | Kejadian | Penerima | Contoh pesan |
  |---|---|---|
  | Tagihan baru | Anggota | "Bagianmu Rp45.000 (3 item). Total utangmu ke Tsaqif di grup ini: Rp185.000." |
  | Anggota membayar | Penalang | "Andika membayar Rp45.000 via QRIS dari total Rp185.000. Sisa setelah dikonfirmasi: Rp140.000." |
  | Pembayaran diterima | Anggota | "Pembayaran Rp45.000 diterima Tsaqif. Sisa utangmu: Rp140.000." / "…sudah LUNAS!" |
  | Pembayaran ditolak | Anggota | "Pembayaran Rp45.000 ditolak Tsaqif. Sisa utangmu tetap Rp185.000." |

Data baru di Firestore: `groups/{groupId}/payments/{paymentId}` dan field `paid_amount_idr` di peserta tagihan.

## 2. Baca Struk dengan AI Gemini (gratis)

Urutan saat pengguna memotret struk:
1. Foto dikompres di `Isolate.run`.
2. Struk dibaca oleh **Gemini** lewat **Firebase AI Logic** (free tier Gemini Developer API, paket Spark gratis, **tanpa API key di kode**).
3. Kalau AI gagal (kuota habis, offline, atau belum diaktifkan), aplikasi otomatis memakai **OCR offline** (ML Kit di Android, Tesseract.js di Web).

Model default: `gemini-3.8-flash`, cadangan `gemini-3.5-flash-lite`. Model bisa diganti dengan `--dart-define=GEMINI_MODEL=...`, dan AI bisa dimatikan dengan `--dart-define=AI_RECEIPT=false`.

## 3. Langkah WAJIB sekali oleh pemilik project Firebase `bagitigakan`

1. **Aktifkan Firebase AI Logic**: Firebase Console → project `bagitigakan` → menu **AI Logic** → **Get started** → pilih **Gemini Developer API**. Tidak perlu kartu kredit, dan tidak ada API key yang perlu disalin ke kode.
2. **Deploy rules Firestore yang baru**. Tanpa langkah ini, pembayaran utang ditolak server (permission-denied):
   ```
   firebase deploy --only firestore:rules
   ```
3. Jalankan `flutter pub get` (paket baru: `firebase_ai`).

## 4. Pengujian

```
flutter test test/debt_ledger_calculator_test.dart
flutter test test/receipt_text_parser_test.dart
```
