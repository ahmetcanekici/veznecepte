import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/app_settings_provider.dart';

Future<void> showLegalDocumentSheet(
  BuildContext context, {
  required bool isPrivacyPolicy,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _LegalDocumentSheet(isPrivacyPolicy: isPrivacyPolicy),
  );
}

class _LegalDocumentSheet extends ConsumerWidget {
  final bool isPrivacyPolicy;

  const _LegalDocumentSheet({required this.isPrivacyPolicy});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);

    final title = isPrivacyPolicy
        ? s.trEn(
            'Gizlilik Politikası & KVKK Aydınlatma Metni',
            'Privacy Policy & Data Protection',
          )
        : s.trEn(
            'Kullanım Koşulları & Abonelik Sözleşmesi (EULA)',
            'Terms of Use & Subscription Agreement (EULA)',
          );

    final body = isPrivacyPolicy
        ? s.trEn(
            '''1. Yerel Öncelikli (Local-First) Veri Mimarisi
VezneCepte; ürün, stok, cari hesap, fatura, kasa, banka ve çek verilerinizi cihazınızın yerel, ilişkisel SQLite veritabanında saklar. Finansal kayıtlarınız izniniz dışında herhangi bir bulut sunucuya aktarılmaz veya üçüncü taraflarla paylaşılmaz.

2. Kamera ve Cihaz İzinleri
• Kamera İzni: Yalnızca barkodlu ürün satışı, yeni ürün ekleme ve stok sayımı sırasında EAN-13/QR barkod okutmak amacıyla cihaz üzerinde anlık olarak kullanılır; hiçbir görüntü kaydedilmez veya dışarı aktarılmaz.
• SMS ve Telefon: Cari hatırlatma veya arama butonlarına dokunduğunuzda yalnızca sizin onayınızla işletim sisteminin varsayılan Telefon/Mesajlar uygulamasını başlatır.

3. Güvenlik ve Şifreleme
Yönetici PIN kodunuz düz metin (plaintext) olarak saklanmaz; kriptografik rastgele tuz (salt) ile SHA-256 özetleme algoritması kullanılarak korunur ve ardışık hatalı girişlere karşı zaman kilitli brute-force koruması uygulanır.

4. Veri Silme ve Taşınabilirlik Hakkı
Ayarlar menüsünden tüm verilerinizi tek dokunuşla JSON/CSV olarak dışa aktarabilir veya "Tüm Verileri Kalıcı Olarak Temizle" seçeneği ile cihazınızdaki tüm kayıtları geri döndürülemez biçimde silebilirsiniz.''',
            '''1. Local-First Data Architecture
VezneCepte stores all products, inventory, contacts, invoices, cash/bank accounts, and check records locally on your device inside an encrypted-PIN-guarded relational SQLite database. Your business data is never uploaded to external servers or sold to third parties.

2. Camera & Device Permissions
• Camera Access: Used strictly in real time on-device to scan EAN-13/QR product barcodes for POS sales and stock counting. No images or video streams are stored or transmitted.
• Phone & SMS: Triggered solely upon explicit user action via system tel: and sms: intents.

3. Security & Cryptographic PIN Protection
Administrator PIN credentials are never stored in plaintext; they are hashed using per-install cryptographic random salt with SHA-256 and protected against brute-force attempts via automatic cooldown lockouts.

4. Data Portability & Erasure
You may export your full database snapshot as JSON/CSV or permanently erase all business records at any time from Settings.''',
          )
        : s.trEn(
            '''1. Hizmet Kapsamı
VezneCepte; ticari işletmeler, mağazalar ve KOBİ'ler için geliştirilmiş stok, cari, barkodlu hızlı satış (POS) ve ön muhasebe yönetim yazılımıdır.

2. Abonelik Planları ve Otomatik Yenileme (StoreKit)
• Başlangıç (Starter) Planı ücretsizdir (15 ürün ve 10 cariye kadar).
• Pro ve İşletme (Business) paketleri Aylık veya Yıllık (%20 indirimli) otomatik yenilenen abonelik seçenekleri sunar.
• Ödeme, satın alma onayında Apple ID / App Store hesabınızdan tahsil edilir. Mevcut dönem bitiminden en az 24 saat önce iptal edilmediği sürece abonelik otomatik yenilenir.
• Aboneliklerinizi satın alma sonrasında cihazınızın App Store Hesap Ayarları > Abonelikler bölümünden yönetebilir ve istediğiniz zaman iptal edebilirsiniz.

3. Sorumluluk Sınırı
Uygulama içi oluşturulan PDF fatura ve cari ekstre belgeleri ön muhasebe ve ticari bilgilendirme amaçlıdır; resmi e-Fatura/e-Arşiv mükellefiyetleriniz için mali müşavirinizin yönlendirmelerine uyunuz. Düzenli olarak Ayarlar > JSON Yedek Dışa Aktar özelliği ile cihaz dışı yedek almanız önerilir.''',
            '''1. Scope of Service
VezneCepte is a commercial inventory, customer ledger, barcode POS, and pre-accounting management application designed for SMBs and retail merchants.

2. Subscriptions & Auto-Renewal (Apple StoreKit)
• Starter tier is free of charge (up to 15 products and 10 contacts).
• Pro and Business tiers are offered as Monthly or Annual (20% savings) auto-renewable subscriptions.
• Payment will be charged to your Apple ID account at confirmation of purchase. Subscriptions automatically renew unless canceled at least 24 hours before the end of the current billing period.
• You can manage and cancel your subscriptions in your App Store Account Settings after purchase.

3. Disclaimer & Backups
PDF invoices and account statements generated within the app serve pre-accounting management purposes. Users are encouraged to create regular external backups using Settings > Export JSON Backup.''',
          );

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      maxChildSize: 0.92,
      minChildSize: 0.45,
      builder: (ctx, scrollCtrl) => ListView(
        controller: scrollCtrl,
        padding: const EdgeInsets.all(20),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(ctx).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const Divider(height: 20),
          Text(
            body,
            style: const TextStyle(fontSize: 13.2, height: 1.5),
          ),
        ],
      ),
    );
  }
}
