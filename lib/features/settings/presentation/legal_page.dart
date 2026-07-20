import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Gizlilik politikasi / kullanici sozlesmesi (placeholder metin).
class LegalPage extends StatelessWidget {
  const LegalPage({super.key, required this.doc});

  final String doc; // 'privacy' | 'terms'

  @override
  Widget build(BuildContext context) {
    final isPrivacy = doc == 'privacy';
    final title = isPrivacy ? 'Gizlilik Politikası' : 'Kullanıcı Sözleşmesi';
    final body = isPrivacy ? _privacy : _terms;
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/settings')),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(title, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 6),
          Text('Son güncelleme: Temmuz 2026',
              style: TextStyle(color: Theme.of(context).colorScheme.outline)),
          const SizedBox(height: 16),
          Text(body, style: const TextStyle(height: 1.5, fontSize: 14)),
          const SizedBox(height: 40),
        ],
      ),
    );
  }
}

const _privacy = '''
Bu politika, Hanio uygulamasını kullanırken toplanan verilerin nasıl işlendiğini açıklar.

1. Toplanan Veriler
Hesap bilgileriniz (ad, e-posta, telefon), şirketinize ait iş verileri (partner, sipariş, tahsilat, ziyaret, stok kayıtları) ve oturum açtığınız cihaz bilgileri sistemde saklanır.

2. Verilerin Kullanımı
Veriler yalnızca hizmetin sunulması, hesabınızın güvenliği ve size ait raporların oluşturulması amacıyla kullanılır. Verileriniz üçüncü taraflarla pazarlama amacıyla paylaşılmaz.

3. Güvenlik
Giriş, tek kullanımlık kod (OTP) ile yapılır. Oturumlar şifrelenmiş belirteçlerle yönetilir; aktif cihazlarınızı Ayarlar'dan görüntüleyip sonlandırabilirsiniz.

4. Veri Silme
Hesabınızı sildiğinizde ilişkili verileriniz kalıcı olarak kaldırılır. Şirket sahibi hesabını silerse şirkete ait tüm veriler de silinir.

5. İletişim
Sorularınız için destek ekibiyle iletişime geçebilirsiniz.
''';

const _terms = '''
Bu sözleşme, Hanio uygulamasını kullanımınıza ilişkin koşulları düzenler.

1. Hizmet
Hanio; partner, sipariş, tahsilat, stok, ziyaret ve görev yönetimi sunan bir iş uygulamasıdır. Hizmet olduğu gibi sağlanır.

2. Hesap Sorumluluğu
Hesabınızın ve giriş kodlarınızın güvenliğinden siz sorumlusunuz. Şirket sahibi, çalışan hesaplarını davet edip yönetebilir.

3. Kabul Edilebilir Kullanım
Uygulamayı yasa dışı amaçlarla veya sistemin bütünlüğünü bozacak şekilde kullanamazsınız.

4. Veriler
Girdiğiniz iş verilerinin doğruluğundan siz sorumlusunuz. Verilerinizi dışa aktarma ve silme hakkına sahipsiniz.

5. Değişiklikler
Bu koşullar zaman zaman güncellenebilir. Önemli değişiklikler uygulama içinde bildirilir.
''';
