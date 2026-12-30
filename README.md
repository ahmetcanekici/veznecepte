# VezneCepte — Ticari Stok, Cari, Finans & Barkodlu POS (ERP)

iOS App Store ve Google Play ticari standartlarında tasarlanmış, **Feature-First Clean Architecture**, **Riverpod 3** ve **SQLite (`PRAGMA foreign_keys = ON`)** tabanlı uçtan uca çalışan mobil ön muhasebe, barkodlu hızlı satış (POS) ve finans yönetim uygulaması.

## Öne Çıkan Özellikler

- **Rol Bazlı Çift Panel & PIN Güvenliği**:
  - **Yönetici (Admin) Paneli**: Finansal KPI'lar, kâr/maliyet analizleri, kasa/banka/virman, çek/senet portföyü, PDF fatura/ekstre, SMS otomasyonu ve Canlı Veritabanı ER Şeması. *(Varsayılan Demo PIN: `1234`)*
  - **Kasiyer / Personel (Staff) Paneli**: Hızlı barkodlu satış (POS), stok görüntüleme/sayım, müşteri kaydı ve gün içi satış özeti. Alış fiyatları, kâr oranları, kasa/banka bakiyeleri ve kritik silme yetkileri gizlidir.
- **Atomik SQLite İşlem Motoru**: Satış, alış, iade, virman, cari tahsilat ve çek ödemeleri tek bir SQL Transaction içinde çalışır; stok, fatura, kasa/banka ve cari bakiye tutarlılığını garanti eder.
- **Kamera + Simülatör Barkod Sistemi**: Gerçek cihazlarda `mobile_scanner` ile anlık EAN-13 okuma; kamera olmayan emülatör/simülatörlerde tek dokunuşla örnek barkod simülasyonu, otomatik EAN-13 üretici ve manuel giriş.
- **SaaS / Freemium Paywall (StoreKit 2 & RevenueCat Hazır)**: Başlangıç (15 ürün / 10 cari limiti), Pro ve İşletme paketleri + tek dokunuşla **"Demo Olarak Planı Aktifleştir"** test modu.
- **Çoklu Dil & Tema**: Anlık **Türkçe (TR) / İngilizce (EN)** geçişi ve **Light / Dark / Sistem** Material 3 Fintech tema desteği.
- **Canlı Veritabanı Şeması (ER Diyagramı)**: `sqlite_master`, `PRAGMA table_info` ve `PRAGMA foreign_key_list` sorgularından canlı çizilen, zoom/pan destekli etkileşimli 2D ER diyagramı ve canlı tablo veri inceleyicisi.

## Çalıştırma

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```
