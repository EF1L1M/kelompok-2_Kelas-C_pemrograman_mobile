// ============================================================================
// ADVANCE DART: MIXIN VALIDASI FORM & KEBIJAKAN KEAMANAN KREDENSIAL
// Penanggung Jawab: Anggota 1 (Bab 2.9 & UFD-1)
// Digunakan pada LoginScreen, RegisterScreen, dan dialog pembuatan Grup/Tagihan.
// ============================================================================

class PasswordStrengthReport {
  final bool hasMinLength;
  final bool hasUppercase;
  final bool hasLowercase;
  final bool hasDigit;
  final bool hasSymbol;
  final bool isNotCommon;

  const PasswordStrengthReport({
    required this.hasMinLength,
    required this.hasUppercase,
    required this.hasLowercase,
    required this.hasDigit,
    required this.hasSymbol,
    required this.isNotCommon,
  });

  bool get meetsPolicy =>
      hasMinLength && hasUppercase && hasLowercase && hasDigit && isNotCommon;

  /// Skor 0..4 untuk indikator visual kekuatan kata sandi
  int get score {
    if (!isNotCommon) return 1;
    int points = 0;
    if (hasMinLength) points++;
    if (hasUppercase && hasLowercase) points++;
    if (hasDigit) points++;
    if (hasSymbol || (hasMinLength && points == 3)) points++;
    return points.clamp(0, 4);
  }

  String get label {
    if (!isNotCommon) return 'Terlalu Umum';
    return switch (score) {
      0 || 1 => 'Lemah',
      2 => 'Cukup',
      3 => 'Kuat',
      _ => 'Sangat Kuat',
    };
  }
}

mixin FormValidatorMixin {
  static final RegExp _emailRegex = RegExp(
    r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9-]+(\.[a-zA-Z0-9-]+)*\.[a-zA-Z]{2,}$',
  );

  static final RegExp _letterRegex = RegExp(r'[A-Za-z]');
  static final RegExp _uppercaseRegex = RegExp(r'[A-Z]');
  static final RegExp _lowercaseRegex = RegExp(r'[a-z]');
  static final RegExp _digitRegex = RegExp(r'[0-9]');
  static final RegExp _symbolRegex = RegExp(r'[!@#$%^&*(),.?":{}|<>_\-+=/\\~`]');

  // Daftar domain email sekali pakai (disposable) yang diblokir saat registrasi
  static const Set<String> _disposableDomains = {
    'mailinator.com',
    'yopmail.com',
    'guerrillamail.com',
    'guerrillamail.net',
    '10minutemail.com',
    'tempmail.com',
    'temp-mail.org',
    'sharklasers.com',
    'trashmail.com',
    'dispostable.com',
    'getnada.com',
    'fakeinbox.com',
    'maildrop.cc',
    'mohmal.com',
    'throwawaymail.com',
    'burnermail.io',
    'grr.la',
  };

  static const Set<String> _commonWeakPasswords = {
    'password',
    'password123',
    'password1',
    '12345678',
    '123456789',
    '1234567890',
    'qwerty123',
    'qwertyuiop',
    'admin123',
    'admin1234',
    'iloveyou1',
    'bagitigakan',
    'bagitigakan123',
    'patungin123',
    'welcome123',
  };

  /// Mengevaluasi kekuatan kata sandi untuk indikator real-time di RegisterScreen
  PasswordStrengthReport evaluatePasswordStrength(String password) {
    final normalized = password.trim().toLowerCase();
    return PasswordStrengthReport(
      hasMinLength: password.length >= 8,
      hasUppercase: _uppercaseRegex.hasMatch(password),
      hasLowercase: _lowercaseRegex.hasMatch(password),
      hasDigit: _digitRegex.hasMatch(password),
      hasSymbol: _symbolRegex.hasMatch(password),
      isNotCommon: normalized.isEmpty || !_commonWeakPasswords.contains(normalized),
    );
  }

  /// Validasi format email + larangan spasi, titik ganda, dan domain disposable
  String? validateEmail(String? value, {bool blockDisposable = true}) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Alamat email wajib diisi';
    }
    if (trimmed.contains(' ') || trimmed.contains('..')) {
      return 'Alamat email tidak boleh mengandung spasi atau titik ganda';
    }
    if (!_emailRegex.hasMatch(trimmed)) {
      return 'Format email tidak valid (contoh: nama@gmail.com)';
    }
    if (blockDisposable) {
      final domain = trimmed.split('@').last.toLowerCase();
      if (_disposableDomains.contains(domain)) {
        return 'Gunakan alamat email aktif pribadi/kampus, bukan email sementara';
      }
    }
    return null;
  }

  /// Validasi kata sandi untuk Login (tetap ramah untuk akun lama)
  String? validatePassword(String? value) {
    final text = value ?? '';
    if (text.isEmpty) {
      return 'Kata sandi wajib diisi';
    }
    if (text.length < 6) {
      return 'Kata sandi minimal terdiri dari 6 karakter';
    }
    return null;
  }

  /// Validasi kata sandi kuat khusus Registrasi (min. 8 karakter + huruf besar, kecil, angka)
  String? validateStrongPassword(String? value) {
    final text = value ?? '';
    if (text.isEmpty) {
      return 'Kata sandi wajib diisi';
    }
    if (text.contains(' ')) {
      return 'Kata sandi tidak boleh mengandung spasi';
    }
    final report = evaluatePasswordStrength(text);
    if (!report.hasMinLength) {
      return 'Kata sandi minimal terdiri dari 8 karakter';
    }
    if (!report.hasUppercase) {
      return 'Tambahkan minimal 1 huruf besar (A-Z)';
    }
    if (!report.hasLowercase) {
      return 'Tambahkan minimal 1 huruf kecil (a-z)';
    }
    if (!report.hasDigit) {
      return 'Tambahkan minimal 1 angka (0-9)';
    }
    if (!report.isNotCommon) {
      return 'Kata sandi terlalu umum. Gunakan kombinasi yang lebih unik';
    }
    return null;
  }

  String? validateFullName(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Nama lengkap wajib diisi';
    }
    if (trimmed.length < 3) {
      return 'Nama lengkap minimal 3 karakter';
    }
    if (!_letterRegex.hasMatch(trimmed)) {
      return 'Nama lengkap harus mengandung huruf';
    }
    return null;
  }

  String? validateInviteCode(String? value) {
    final trimmed = value?.trim().toUpperCase() ?? '';
    if (trimmed.isEmpty) {
      return 'Kode undangan wajib diisi';
    }
    if (trimmed.length < 5) {
      return 'Kode undangan minimal 5 karakter (contoh: KOS26A)';
    }
    return null;
  }

  String? validateRequiredText(String? value, {String fieldName = 'Kolom ini'}) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName tidak boleh kosong';
    }
    return null;
  }

  String? validatePositiveNumber(String? value, {String fieldName = 'Nominal'}) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName wajib diisi';
    }
    final parsed = double.tryParse(value.replaceAll(',', '.'));
    if (parsed == null || parsed <= 0) {
      return '$fieldName harus berupa angka lebih dari 0';
    }
    return null;
  }
}
