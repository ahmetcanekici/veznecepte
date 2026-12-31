import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../providers/app_settings_provider.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

Future<String?> showBarcodeScannerSheet(
  BuildContext context, {
  String? title,
  bool allowNewRandomBarcode = false,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => BarcodeScannerSheet(
      title: title,
      allowNewRandomBarcode: allowNewRandomBarcode,
    ),
  );
}

class BarcodeScannerSheet extends ConsumerStatefulWidget {
  final String? title;
  final bool allowNewRandomBarcode;

  const BarcodeScannerSheet({
    super.key,
    this.title,
    this.allowNewRandomBarcode = false,
  });

  @override
  ConsumerState<BarcodeScannerSheet> createState() =>
      _BarcodeScannerSheetState();
}

class _BarcodeScannerSheetState extends ConsumerState<BarcodeScannerSheet> {
  late final MobileScannerController _scannerController;
  final TextEditingController _manualCtrl = TextEditingController();
  bool _hasPopped = false;
  bool _torchOn = false;

  @override
  void initState() {
    super.initState();
    _scannerController = MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
    );
  }

  @override
  void dispose() {
    _scannerController.dispose();
    _manualCtrl.dispose();
    super.dispose();
  }

  void _submitCode(String code) {
    final trimmed = code.trim();
    if (_hasPopped || trimmed.isEmpty) return;
    _hasPopped = true;
    HapticFeedback.mediumImpact();
    Navigator.of(context).pop(trimmed);
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final productsAsync = ref.watch(allProductsProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 12,
        bottom: MediaQuery.of(context).viewInsets.bottom + 18,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(
                  Icons.qr_code_scanner_rounded,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.title ??
                        s.trEn(
                          'Barkod Okuyucu & Hızlı Seçim',
                          'Barcode Scanner & Quick Pick',
                        ),
                    style: const TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: s.trEn('Fener', 'Torch'),
                  onPressed: () async {
                    try {
                      await _scannerController.toggleTorch();
                      if (mounted) setState(() => _torchOn = !_torchOn);
                    } catch (_) {}
                  },
                  icon: Icon(
                    _torchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 8),
            // Live Camera Viewport with Simulator Fallback
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: SizedBox(
                height: 210,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    MobileScanner(
                      controller: _scannerController,
                      onDetect: (capture) {
                        for (final b in capture.barcodes) {
                          final raw = b.rawValue;
                          if (raw != null && raw.trim().isNotEmpty) {
                            _submitCode(raw);
                            break;
                          }
                        }
                      },
                      errorBuilder: (ctx, error) {
                        return Container(
                          color: isDark
                              ? AppColors.darkElevated
                              : const Color(0xFF0F172A),
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.videocam_off_outlined,
                                color: Colors.white70,
                                size: 34,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                s.trEn(
                                  'Kamera Erişimi Kapalı veya Kullanılamıyor',
                                  'Camera Unavailable — Use Manual or Quick Pick',
                                ),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                s.trEn(
                                  'Aşağıdaki kayıtlı ürün barkodlarına dokunarak veya manuel barkod girerek işlem yapabilirsiniz.',
                                  'Tap any saved product barcode chip below or enter an EAN-13 barcode manually.',
                                ),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    // Scan Reticle Frame
                    IgnorePointer(
                      child: Center(
                        child: Container(
                          width: 220,
                          height: 110,
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: AppColors.emerald,
                              width: 2,
                            ),
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            // Manual Entry Bar
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _manualCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      hintText: s.trEn(
                        'Manuel EAN-13 barkod girin...',
                        'Enter EAN-13 barcode manually...',
                      ),
                      prefixIcon: const Icon(Icons.keyboard_alt_outlined),
                    ),
                    onSubmitted: _submitCode,
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () => _submitCode(_manualCtrl.text),
                  child: Text(s.trEn('Okut', 'Use')),
                ),
              ],
            ),
            const SizedBox(height: 14),
            // Simulator Quick Barcodes
            Row(
              children: [
                const Icon(
                  Icons.bolt_rounded,
                  size: 17,
                  color: AppColors.amber,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    s.trEn(
                      'Kayıtlı Ürün Barkodları (Hızlı Seçim)',
                      'Saved Product Barcodes (1-Tap Pick)',
                    ),
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (widget.allowNewRandomBarcode)
                  TextButton.icon(
                    onPressed: () =>
                        _submitCode(AppFormatters.generateValidEan13()),
                    icon: const Icon(Icons.auto_awesome_rounded, size: 15),
                    label: Text(
                      s.trEn('Yeni EAN-13 Üret', 'Generate EAN-13'),
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            productsAsync.when(
              data: (products) => SizedBox(
                height: 92,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: products.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (ctx, idx) {
                    final p = products[idx];
                    return InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => _submitCode(p.barcode),
                      child: Container(
                        width: 175,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: theme.cardTheme.color,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isDark
                                ? AppColors.darkBorder
                                : AppColors.lightBorder,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              p.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Row(
                              children: [
                                const Icon(
                                  Icons.qr_code_2_rounded,
                                  size: 13,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    p.barcode,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              loading: () => const SizedBox(
                height: 48,
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (_, _) => const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}
