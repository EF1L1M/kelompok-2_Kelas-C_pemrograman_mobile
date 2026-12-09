// =============================================================================
// Tugas 2 - Studi Kasus 2: Simple Shopping Cart
// Nama : Andika Fauzan Sunarko
// NIM  : D121241091
//
// Program menghitung subtotal tiap barang, total belanja, diskon bertingkat,
// dan total bayar. Program juga memberi tahu berapa lagi belanja yang
// dibutuhkan untuk mendapat diskon tingkat berikutnya.
//
// Aturan diskon:
//   total >= Rp500.000 -> diskon 10%
//   total >= Rp250.000 -> diskon 5%
//   selain itu          -> tanpa diskon
//
// Jalankan: dart run tugas2_simple_shopping_cart.dart
// =============================================================================

// Extension: format angka menjadi Rupiah, contoh 316500 -> Rp316.500
extension FormatRupiah on num {
  String get rupiah {
    final angka = round().abs().toString().replaceAllMapped(
          RegExp(r'\B(?=(\d{3})+(?!\d))'),
          (_) => '.',
        );
    return '${this < 0 ? '-' : ''}Rp$angka';
  }
}

class TingkatDiskon {
  final int minimalBelanja;
  final int persen;

  const TingkatDiskon(this.minimalBelanja, this.persen);
}

// Diurutkan dari diskon terbesar ke terkecil
const daftarDiskon = <TingkatDiskon>[
  TingkatDiskon(500000, 10),
  TingkatDiskon(250000, 5),
];

class ItemKeranjang {
  final String nama;
  final int harga;
  final int jumlah;

  const ItemKeranjang(this.nama, this.harga, this.jumlah);

  int get subtotal => harga * jumlah;
}

class Keranjang {
  final List<ItemKeranjang> _items = [];

  List<ItemKeranjang> get items => List.unmodifiable(_items);

  void tambah(String nama, int harga, {int jumlah = 1}) {
    _items.add(ItemKeranjang(nama, harga, jumlah));
  }

  int get totalBelanja => _items.fold(0, (total, item) => total + item.subtotal);

  int get jumlahBarang => _items.fold(0, (total, item) => total + item.jumlah);

  int get persenDiskon {
    for (final tingkat in daftarDiskon) {
      if (totalBelanja >= tingkat.minimalBelanja) return tingkat.persen;
    }
    return 0;
  }

  int get nominalDiskon => totalBelanja * persenDiskon ~/ 100;

  int get totalBayar => totalBelanja - nominalDiskon;

  // Tingkat diskon berikutnya yang belum tercapai (null bila sudah maksimal)
  TingkatDiskon? get diskonBerikutnya {
    TingkatDiskon? berikutnya;
    for (final tingkat in daftarDiskon) {
      if (totalBelanja < tingkat.minimalBelanja) berikutnya = tingkat;
    }
    return berikutnya;
  }
}

void cetakGaris([String karakter = '-']) => print(karakter * 52);

void main() {
  final keranjang = Keranjang()
    ..tambah('Buku Tulis A5', 8500, jumlah: 5)
    ..tambah('Pulpen Gel 0.5', 6000, jumlah: 4)
    ..tambah('Kalkulator Ilmiah', 185000)
    ..tambah('Flashdisk 32GB', 65000);

  cetakGaris('=');
  print('           SIMPLE SHOPPING CART - TOKO ATK KAMPUS');
  cetakGaris('=');

  final items = keranjang.items;
  for (var i = 0; i < items.length; i++) {
    final item = items[i];
    print('${i + 1}. ${item.nama}');
    print('   ${item.harga.rupiah} x ${item.jumlah}'.padRight(36) +
        item.subtotal.rupiah.padLeft(16));
  }

  cetakGaris();
  print('Jumlah barang'.padRight(36) + '${keranjang.jumlahBarang} pcs'.padLeft(16));
  print('Total belanja'.padRight(36) + keranjang.totalBelanja.rupiah.padLeft(16));
  if (keranjang.persenDiskon > 0) {
    print('Diskon ${keranjang.persenDiskon}%'.padRight(36) +
        '-${keranjang.nominalDiskon.rupiah}'.padLeft(16));
  } else {
    print('Diskon'.padRight(36) + 'Tidak ada'.padLeft(16));
  }
  cetakGaris();
  print('TOTAL BAYAR'.padRight(36) + keranjang.totalBayar.rupiah.padLeft(16));
  cetakGaris('=');

  final berikutnya = keranjang.diskonBerikutnya;
  if (berikutnya != null) {
    final kurang = berikutnya.minimalBelanja - keranjang.totalBelanja;
    print('Info: belanja ${kurang.rupiah} lagi untuk dapat '
        'diskon ${berikutnya.persen}%.');
  } else {
    print('Info: kamu sudah mendapat diskon terbesar!');
  }
}
