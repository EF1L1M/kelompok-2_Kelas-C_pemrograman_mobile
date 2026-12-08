import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_components.dart';

// ============================================================================
// HALAMAN DOKUMEN LEGAL PUBLIK — KEBIJAKAN PRIVASI & SYARAT & KETENTUAN
// Dapat diakses tanpa login (/legal/privacy & /legal/terms) sehingga aman
// dipakai di layar Daftar/Masuk maupun sebagai tautan publik Google Play.
// ============================================================================

enum LegalDocumentType {
  privacy,
  terms,
}

class LegalDocumentScreen extends StatelessWidget {
  final LegalDocumentType type;

  const LegalDocumentScreen({
    super.key,
    required this.type,
  });

  static const String supportEmail = 'dukungan@bagitigakan.app';
  static const String effectiveDate = '2 Desember 2026';

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDesktop = ResponsiveLayout.isDesktop(context);
    final hPad = ResponsiveLayout.horizontalPadding(context);
    final isPrivacy = type == LegalDocumentType.privacy;
    final title = isPrivacy ? 'Kebijakan Privasi' : 'Syarat & Ketentuan';
    final sections = isPrivacy ? _privacySections : _termsSections;

    return Scaffold(
      backgroundColor: c.canvas,
      appBar: AppBar(
        backgroundColor: isDesktop ? c.surface : c.canvas,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/login');
            }
          },
        ),
        title: Text(title),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: TextButton(
              onPressed: () {
                final target = isPrivacy ? '/legal/terms' : '/legal/privacy';
                context.go(target);
              },
              child: Text(
                isPrivacy ? 'Syarat & Ketentuan' : 'Kebijakan Privasi',
              ),
            ),
          ),
        ],
        bottom: isDesktop
            ? PreferredSize(
                preferredSize: const Size.fromHeight(1),
                child: Divider(height: 1, color: c.border),
              )
            : null,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: ListView(
            padding: EdgeInsets.fromLTRB(hPad, 20, hPad, 40),
            children: [
              AppSurfaceCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const BagiTigaKanLogo(size: 32),
                        const SizedBox(width: 10),
                        const BagiTigaKanWordmark(fontSize: 18),
                        const Spacer(),
                        StatusTag(
                          label: 'Versi 1.0',
                          backgroundColor: c.surfaceSubtle,
                          foregroundColor: c.ink,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.5,
                        color: c.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Berlaku sejak $effectiveDate · Berlaku untuk aplikasi Android dan Web BagiTigaKan.',
                      style: TextStyle(
                        fontSize: 13,
                        color: c.mutedInk,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              ...sections.map(
                (section) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: AppSurfaceCard(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          section.heading,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                            color: c.ink,
                          ),
                        ),
                        const SizedBox(height: 8),
                        for (int i = 0; i < section.paragraphs.length; i++) ...[
                          if (i > 0) const SizedBox(height: 8),
                          Text(
                            section.paragraphs[i],
                            style: TextStyle(
                              fontSize: 13.8,
                              height: 1.55,
                              color: c.mutedInk,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              AppSurfaceCard(
                color: c.sageWash,
                borderColor: c.primary.withValues(alpha: 0.28),
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.mail_outline_rounded,
                      size: 20,
                      color: c.primary,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Butuh bantuan atau pertanyaan privasi?',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: c.ink,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Hubungi kami melalui email $supportEmail dengan menyertakan alamat email akunmu.',
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.45,
                              color: c.mutedInk,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LegalSection {
  final String heading;
  final List<String> paragraphs;

  const _LegalSection({
    required this.heading,
    required this.paragraphs,
  });
}

const List<_LegalSection> _privacySections = [
  _LegalSection(
    heading: '1. Data yang Kami Kumpulkan',
    paragraphs: [
      'Saat kamu membuat akun dan menggunakan BagiTigaKan, kami hanya menyimpan data yang diperlukan agar fitur patungan grup berjalan dengan baik:',
      '• Identitas Akun: nama lengkap, alamat email, dan foto profil (jika kamu masuk menggunakan Akun Google).\n'
          '• Info Tujuan Transfer (Opsional): catatan nomor rekening bank atau e-wallet yang kamu tulis sendiri agar teman satu grup tahu ke mana harus mentransfer.\n'
          '• Data Patungan: nama grup, kode undangan, daftar anggota, catatan tagihan, daftar item pesanan, klaim pembayaran, dan riwayat notifikasi.',
    ],
  ),
  _LegalSection(
    heading: '2. Foto Struk, Kamera & Pemrosesan AI / OCR',
    paragraphs: [
      'Izin kamera dan galeri hanya diminta ketika kamu memilih fitur Pindai Struk.',
      '• Jika opsi "Pindai Struk dengan AI (Gemini)" di Pengaturan aktif, foto struk yang sudah dikompresi dikirim sementara ke layanan Gemini melalui Firebase AI Logic untuk membaca nama item dan harga.\n'
          '• Jika opsi tersebut kamu matikan, foto diproses secara lokal di perangkat (Google ML Kit di Android atau Tesseract di browser) tanpa mengirim gambar ke layanan AI.\n'
          '• BagiTigaKan tidak menyimpan file foto struk secara permanen di server kami — yang disimpan ke grup hanyalah teks item dan angka nominal yang kamu setujui saat menyimpan tagihan.',
    ],
  ),
  _LegalSection(
    heading: '3. Penyimpanan, Keamanan & Pihak Ketiga',
    paragraphs: [
      'Data akun dan transaksi patungan disimpan menggunakan layanan Google Firebase (Firebase Authentication dan Cloud Firestore di wilayah asia-southeast2) dengan enkripsi saat transmisi (HTTPS/TLS) serta aturan akses berbasis keanggotaan grup.',
      'Untuk konversi mata uang asing ke Rupiah, aplikasi mengambil data kurs publik dari Frankfurter API tanpa mengirimkan data pribadimu. BagiTigaKan tidak menjual data pengguna kepada pihak ketiga dan tidak menampilkan iklan berbasis pelacakan.',
    ],
  ),
  _LegalSection(
    heading: '4. Hak Pengguna & Penghapusan Akun',
    paragraphs: [
      'Sesuai prinsip perlindungan data pribadi (UU PDP Indonesia), kamu memiliki kendali penuh atas datamu:',
      '• Mengubah nama tampilan dan info rekening kapan saja di menu Pengaturan.\n'
          '• Mengatur preferensi pemindaian AI/OCR, tema, dan banner notifikasi di perangkatmu.\n'
          '• Menghapus akun secara permanen kapan saja melalui menu Pengaturan → Hapus Akun Permanen. Penghapusan akun akan menghapus profil autentikasi serta data profilmu di server secara permanen.',
    ],
  ),
];

const List<_LegalSection> _termsSections = [
  _LegalSection(
    heading: '1. Ruang Lingkup Layanan',
    paragraphs: [
      'BagiTigaKan adalah aplikasi pencatatan dan pembagian tagihan patungan (split-bill) untuk grup teman, keluarga, maupun komunitas. Dengan mendaftar atau masuk ke aplikasi, kamu menyetujui Syarat & Ketentuan ini serta Kebijakan Privasi BagiTigaKan.',
    ],
  ),
  _LegalSection(
    heading: '2. Bukan Lembaga Keuangan atau Pemegang Dana',
    paragraphs: [
      'BagiTigaKan semata-mata berfungsi sebagai alat bantu hitung dan buku catatan digital bersama. Kami bukan bank, bukan dompet digital, dan bukan penyelenggara jasa pembayaran.',
      'Seluruh perpindahan uang (transfer bank, QRIS, tunai, maupun e-wallet) dilakukan langsung antar pengguna di luar aplikasi. BagiTigaKan tidak menahan dana, tidak memungut komisi transaksi, dan tidak bertanggung jawab atas sengketa pembayaran antar anggota grup.',
    ],
  ),
  _LegalSection(
    heading: '3. Akurasi Hasil Pindai Struk & Kurs',
    paragraphs: [
      'Fitur Pindai Struk (baik AI Gemini maupun OCR lokal) serta kurs mata uang dari Frankfurter API disediakan untuk mempermudah pengisian data. Kamu wajib memeriksa kembali nama item, kuantitas, pajak, layanan, diskon, dan kurs sebelum menyimpan atau membagikan tagihan.',
    ],
  ),
  _LegalSection(
    heading: '4. Tanggung Jawab Akun & Perilaku Pengguna',
    paragraphs: [
      '• Kamu bertanggung jawab menjaga kerahasiaan akses akun email dan kata sandimu.\n'
          '• Pastikan data rekening/e-wallet yang kamu cantumkan adalah milikmu sendiri dan akurat.\n'
          '• Dilarang menyalahgunakan aplikasi untuk penipuan, pengiriman spam pengingat, atau tindakan melanggar hukum yang berlaku.',
    ],
  ),
  _LegalSection(
    heading: '5. Perubahan Ketentuan',
    paragraphs: [
      'Kami dapat memperbarui Syarat & Ketentuan maupun Kebijakan Privasi ini sewaktu-waktu seiring pengembangan fitur aplikasi. Versi terbaru akan selalu tersedia di halaman ini beserta tanggal berlakunya.',
    ],
  ),
];
