// Studi Kasus 2 - Simple Shopping Cart

// Memformat angka menjadi teks Rupiah (contoh: 250000 -> Rp250.000)
String formatKeRupiah(num nilai) {
  final String teksAngka = nilai.round().toString();
  final StringBuffer hasil = StringBuffer();

  for (int i = 0; i < teksAngka.length; i++) {
    final int posisiDariBelakang = teksAngka.length - i;
    if (i > 0 && posisiDariBelakang % 3 == 0) {
      hasil.write('.');
    }
    hasil.write(teksAngka[i]);
  }
  return 'Rp$hasil';
}

// Menentukan persentase diskon berdasarkan total belanja
int hitungPersenDiskon(int totalBelanja) {
  if (totalBelanja >= 500000) return 10;
  if (totalBelanja >= 250000) return 5;
  return 0;
}

// Model data untuk setiap item di keranjang
class ItemBelanja {
  final String namaProduk;
  final int hargaSatuan;
  final int kuantitas;

  ItemBelanja({
    required this.namaProduk,
    required this.hargaSatuan,
    required this.kuantitas,
  });

  // Menghitung subtotal untuk item ini
  int get subtotal => hargaSatuan * kuantitas;
}

void main() {
  // Daftar produk di keranjang (data dibuat berbeda sebagai sampel)
  final List<ItemBelanja> daftarKeranjang = [
    ItemBelanja(namaProduk: 'Headset Gaming', hargaSatuan: 280000, kuantitas: 1),
    ItemBelanja(namaProduk: 'Flashdisk 64GB', hargaSatuan: 85000, kuantitas: 2),
    ItemBelanja(namaProduk: 'Holder Laptop', hargaSatuan: 95000, kuantitas: 1),
    ItemBelanja(namaProduk: 'Pembersih Layar', hargaSatuan: 30000, kuantitas: 2),
  ];

  int subtotalKeseluruhan = 0;

  print('==============================================');
  print('            STRUK KERANJANG BELANJA           ');
  print('==============================================');

  for (int i = 0; i < daftarKeranjang.length; i++) {
    final item = daftarKeranjang[i];
    final int subItem = item.subtotal;
    subtotalKeseluruhan += subItem;

    print('${i + 1}. ${item.namaProduk}');
    print('   ${formatKeRupiah(item.hargaSatuan)} x ${item.kuantitas} = ${formatKeRupiah(subItem)}');
  }

  final int persenDiskon = hitungPersenDiskon(subtotalKeseluruhan);
  final int potonganHarga = (subtotalKeseluruhan * persenDiskon) ~/ 100;
  final int totalAkhir = subtotalKeseluruhan - potonganHarga;

  print('----------------------------------------------');
  print('Subtotal       : ${formatKeRupiah(subtotalKeseluruhan)}');
  if (persenDiskon > 0) {
    print('Diskon ($persenDiskon%)    : -${formatKeRupiah(potonganHarga)}');
  } else {
    print('Diskon         : Tidak ada diskon');
  }
  print('TOTAL BAYAR    : ${formatKeRupiah(totalAkhir)}');
  print('==============================================');
}