import 'package:flutter/material.dart';

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tentang Pulih')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: const [
          Text('Pulih', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          SizedBox(height: 8),
          Text(
            'Aplikasi pelaporan dan pemulihan lahan bekas tambang. '
            'Laporan warga diverifikasi oleh admin desa, lalu dapat dipantau '
            'status dan progres pemulihannya.',
          ),
          SizedBox(height: 24),
          Text('Privasi', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          SizedBox(height: 8),
          Text(
            'Lokasi dan foto hanya dikirim setelah Anda menekan Simpan. '
            'Foto diproses di perangkat: EXIF (termasuk lokasi kamera) dibuang '
            'dan ukuran dikompres sebelum dikirim. Laporan anonim tidak '
            'menyertakan kontak. Data yang sudah terverifikasi dapat dilihat '
            'publik di peta tanpa identitas pelapor.',
          ),
          SizedBox(height: 24),
          Text('Kontak', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          SizedBox(height: 8),
          Text('Pertanyaan atau koreksi data: hubungi admin desa setempat.'),
        ],
      ),
    );
  }
}
