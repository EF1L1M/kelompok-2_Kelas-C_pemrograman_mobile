# kelompok-2_Kelas-C_pemrograman_mobile

## Anggota Kelompok 2
* Muh. Tsaqif Ausaf — D121241012 — @EF1L1M
* Zaky Ahmad Ghufran Azuz — D121241039 — @Stecuu25
* Andika Fauzan Sunarko — D121241091 — @Anzarko

---

## Proyek Akhir: BagiTigaKan (`÷ split_fairly(n)`) — Smart Split-Bill & Budget

Aplikasi **BagiTigaKan** untuk pengelolaan grup patungan, ekstraksi struk otomatis (OCR), konversi kurs mata uang asing ke Rupiah, pembagian proporsional pajak/layanan/diskon tanpa selisih pembulatan, serta pelacakan pelunasan tagihan secara *real-time* berbasis **Firebase Authentication** dan **Cloud Firestore**.

### Fitur Utama
1. **Autentikasi Sungguhan & Otorisasi Berbasis Peran (RBAC)**
   - Registrasi akun baru, Login, Reset Kata Sandi, dan sesi persisten menggunakan **Firebase Auth**, *Auth Guard* (`GoRouter`), serta Firestore Security Rules untuk pemisahan hak akses **Admin Grup**, **Anggota Grup**, dan **Pembuat/Penalang Tagihan**.
2. **Manajemen Grup & Kode Undangan Unik**
   - Pembuatan grup patungan baru dengan transaksi atomik *invite code* unik 6 karakter, gabung grup via kode, tambah anggota melalui email terdaftar, pencarian grup, dan pengelolaan anggota grup secara *real-time*.
3. **Pindai Struk Otomatis (Smart OCR) & Konversi Kurs**
   - Ekstraksi rincian item dan pajak dari struk belanja di *background isolate* (`Isolate.run`) serta konversi mata uang asing (`USD`, `SGD`, `EUR`, `JPY`, `MYR`) ke `IDR` melalui **Frankfurter API v2**.
4. **Pembagian Tagihan Proporsional Tanpa Selisih**
   - Penandaan anggota per item pesanan dengan kalkulasi pajak restoran (PB1), biaya layanan, dan diskon secara proporsional otomatis (selisih pembulatan Rp 0).
5. **Pelacakan Pelunasan Real-Time & Pengingat Pembayaran**
   - Konfirmasi pembayaran oleh peserta, verifikasi lunas/tolak oleh pembuat tagihan, indikator *progress* pelunasan, serta notifikasi pengingat pembayaran tersimpan di Firestore.

---

