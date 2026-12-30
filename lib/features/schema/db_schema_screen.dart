import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/models/report_models.dart';
import '../../data/repositories/erp_repository.dart';

class DbSchemaScreen extends ConsumerStatefulWidget {
  const DbSchemaScreen({super.key});

  @override
  ConsumerState<DbSchemaScreen> createState() => _DbSchemaScreenState();
}

class _DbSchemaScreenState extends ConsumerState<DbSchemaScreen> {
  final TransformationController _transformCtrl = TransformationController();
  bool _listMode = false;

  @override
  void initState() {
    super.initState();
    _transformCtrl.value = Matrix4.identity()..scaleByDouble(0.78, 0.78, 1.0, 1.0);
  }

  @override
  void dispose() {
    _transformCtrl.dispose();
    super.dispose();
  }

  void _resetZoom() {
    setState(() {
      _transformCtrl.value = Matrix4.identity()
        ..scaleByDouble(0.78, 0.78, 1.0, 1.0);
    });
  }

  /// Assigns deterministic 2D coordinates on the ER canvas so relational parent -> child links flow cleanly left-to-right.
  Map<String, Rect> _computeErLayout(List<SchemaTableInfo> tables) {
    const double cardWidth = 265;
    const double colGap = 110;
    const double rowGap = 32;

    // 3-tier relational topology: Master Entities -> Core Documents -> Transactional Ledgers
    const columnAssignment = <String, int>{
      'categories': 0,
      'contacts': 0,
      'accounts': 0,
      'products': 1,
      'invoices': 1,
      'checks_notes': 1,
      'sms_logs': 1,
      'invoice_items': 2,
      'stock_movements': 2,
      'contact_transactions': 2,
      'account_transactions': 2,
    };

    final grouped = <int, List<SchemaTableInfo>>{0: [], 1: [], 2: []};
    for (final t in tables) {
      final col = columnAssignment[t.name] ?? 2;
      grouped.putIfAbsent(col, () => []).add(t);
    }

    final rects = <String, Rect>{};
    for (final entry in grouped.entries) {
      final colIndex = entry.key;
      final x = 40.0 + colIndex * (cardWidth + colGap);
      double y = 40.0;
      for (final tbl in entry.value) {
        final cardHeight = 62.0 + (tbl.columns.length * 24.0);
        rects[tbl.name] = Rect.fromLTWH(x, y, cardWidth, cardHeight);
        y += cardHeight + rowGap;
      }
    }
    return rects;
  }

  Future<void> _showTableInspectorSheet(SchemaTableInfo table) async {
    final s = ref.read(stringsProvider);
    final repo = ref.read(erpRepositoryProvider);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        maxChildSize: 0.94,
        minChildSize: 0.45,
        builder: (ctx, scrollCtrl) => ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.all(20),
          children: [
            Row(
              children: [
                const Icon(Icons.storage_rounded, color: AppColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${table.name} (${table.rowCount} ${s.trEn("kayıt", "rows")})',
                    style: const TextStyle(
                      fontSize: 18,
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
            if (table.foreignKeys.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                s.trEn(
                  'Foreign Key İlişkileri (PRAGMA foreign_key_list)',
                  'Foreign Key Constraints (PRAGMA foreign_key_list)',
                ),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                ),
              ),
              const SizedBox(height: 6),
              for (final fk in table.foreignKeys)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: StatusPill(
                    label:
                        '${fk.fromColumn} → ${fk.toTable}.${fk.toColumn} (ON DELETE ${fk.onDelete})',
                    color: AppColors.primary,
                    icon: Icons.link_rounded,
                  ),
                ),
            ],
            const SizedBox(height: 14),
            Text(
              'SQLite DDL (sqlite_master)',
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13.5,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(12),
              ),
              child: SelectableText(
                table.createSql,
                style: const TextStyle(
                  color: Color(0xFFE2E8F0),
                  fontFamily: 'monospace',
                  fontSize: 11.5,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              s.trEn(
                'Canlı Tablo Kayıtları (Son 20 Satır)',
                'Live Table Rows (Latest 20)',
              ),
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13.5,
              ),
            ),
            const SizedBox(height: 8),
            FutureBuilder<List<Map<String, Object?>>>(
              future: repo.fetchTableSampleRows(table.name),
              builder: (ctx, snap) {
                if (!snap.hasData) {
                  return const Padding(
                    padding: EdgeInsets.all(20),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                final rows = snap.data!;
                if (rows.isEmpty) {
                  return Text(
                    s.trEn('Tabloda kayıt yok.', 'Table is currently empty.'),
                  );
                }
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    headingRowHeight: 38,
                    dataRowMinHeight: 34,
                    dataRowMaxHeight: 42,
                    columns: table.columns
                        .map(
                          (c) => DataColumn(
                            label: Text(
                              c.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                    rows: rows
                        .map(
                          (r) => DataRow(
                            cells: table.columns
                                .map(
                                  (c) => DataCell(
                                    ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 180,
                                      ),
                                      child: Text(
                                        '${r[c.name] ?? "NULL"}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 11.5),
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                        )
                        .toList(),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final schemaAsync = ref.watch(liveSchemaProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text(s.modSchema),
        actions: [
          IconButton(
            tooltip: _listMode
                ? s.trEn('2D ER Diyagramı', '2D ER Canvas')
                : s.trEn('Liste Görünümü', 'List View'),
            onPressed: () => setState(() => _listMode = !_listMode),
            icon: Icon(
              _listMode ? Icons.account_tree_rounded : Icons.view_list_rounded,
            ),
          ),
          if (!_listMode)
            IconButton(
              tooltip: s.trEn('Zoom Sıfırla', 'Reset Zoom'),
              onPressed: _resetZoom,
              icon: const Icon(Icons.center_focus_strong_rounded),
            ),
          IconButton(
            tooltip: s.trEn('Canlı Yenile', 'Refresh Live'),
            onPressed: () => ref.invalidate(liveSchemaProvider),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: schemaAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Hata: $e')),
        data: (tables) {
          int totalRows = 0;
          int totalFks = 0;
          for (final t in tables) {
            totalRows += t.rowCount;
            totalFks += t.foreignKeys.length;
          }

          final rects = _computeErLayout(tables);
          double canvasWidth = 1200;
          double canvasHeight = 1400;
          for (final r in rects.values) {
            canvasWidth = max(canvasWidth, r.right + 80);
            canvasHeight = max(canvasHeight, r.bottom + 80);
          }

          return Column(
            children: [
              // Live Introspection Status Strip
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.darkSurface
                      : AppColors.lightSurface,
                  border: Border(
                    bottom: BorderSide(
                      color: isDark
                          ? AppColors.darkBorder
                          : AppColors.lightBorder,
                    ),
                  ),
                ),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const StatusPill(
                      label: 'PRAGMA foreign_keys = ON',
                      color: AppColors.emerald,
                      icon: Icons.verified_rounded,
                    ),
                    StatusPill(
                      label:
                          '${tables.length} ${s.trEn("Tablo", "Tables")}',
                      color: AppColors.primary,
                    ),
                    StatusPill(
                      label: '$totalFks FK ${s.trEn("İlişki", "Relations")}',
                      color: AppColors.violet,
                    ),
                    StatusPill(
                      label: '$totalRows ${s.trEn("Canlı Kayıt", "Live Rows")}',
                      color: AppColors.amber,
                    ),
                  ],
                ),
              ),

              Expanded(
                child: _listMode
                    ? ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: tables.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (ctx, idx) => _SchemaTableCard(
                          table: tables[idx],
                          isDark: isDark,
                          onTap: () => _showTableInspectorSheet(tables[idx]),
                        ),
                      )
                    : InteractiveViewer(
                        transformationController: _transformCtrl,
                        constrained: false,
                        boundaryMargin: const EdgeInsets.all(240),
                        minScale: 0.32,
                        maxScale: 2.2,
                        child: SizedBox(
                          width: canvasWidth,
                          height: canvasHeight,
                          child: Stack(
                            children: [
                              // Background Dot Grid + FK Bezier Lines Painter
                              Positioned.fill(
                                child: CustomPaint(
                                  painter: _ErRelationshipPainter(
                                    tables: tables,
                                    tableRects: rects,
                                    isDark: isDark,
                                  ),
                                ),
                              ),
                              // Positioned Table Nodes
                              for (final tbl in tables)
                                if (rects.containsKey(tbl.name))
                                  Positioned(
                                    left: rects[tbl.name]!.left,
                                    top: rects[tbl.name]!.top,
                                    width: rects[tbl.name]!.width,
                                    child: _SchemaTableCard(
                                      table: tbl,
                                      isDark: isDark,
                                      onTap: () =>
                                          _showTableInspectorSheet(tbl),
                                    ),
                                  ),
                            ],
                          ),
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SchemaTableCard extends StatelessWidget {
  final SchemaTableInfo table;
  final bool isDark;
  final VoidCallback onTap;

  const _SchemaTableCard({
    required this.table,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isDark ? AppColors.darkSurface : Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: AppColors.primary.withValues(alpha: isDark ? 0.5 : 0.32),
              width: 1.3,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.06),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Table Title Bar
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: const BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.table_chart_rounded,
                      color: Colors.white,
                      size: 15,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        table.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${table.rowCount}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Columns List
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                child: Column(
                  children: table.columns.map((col) {
                    return SizedBox(
                      height: 23,
                      child: Row(
                        children: [
                          if (col.isPrimaryKey)
                            _KeyMicroBadge(
                              text: 'PK',
                              color: AppColors.amber,
                            )
                          else if (col.isForeignKey)
                            _KeyMicroBadge(
                              text: 'FK',
                              color: AppColors.violet,
                            )
                          else
                            const SizedBox(width: 24),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              col.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.3,
                                fontWeight: col.isPrimaryKey || col.isForeignKey
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                          Text(
                            col.type,
                            style: TextStyle(
                              fontSize: 9.8,
                              fontFamily: 'monospace',
                              color: isDark
                                  ? AppColors.darkSubtext
                                  : AppColors.lightSubtext,
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KeyMicroBadge extends StatelessWidget {
  final String text;
  final Color color;

  const _KeyMicroBadge({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 24,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 8.8,
          fontWeight: FontWeight.w900,
          color: color,
        ),
      ),
    );
  }
}

class _ErRelationshipPainter extends CustomPainter {
  final List<SchemaTableInfo> tables;
  final Map<String, Rect> tableRects;
  final bool isDark;

  _ErRelationshipPainter({
    required this.tables,
    required this.tableRects,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Subtle engineering dot grid
    final dotPaint = Paint()
      ..color = (isDark ? Colors.white : Colors.black).withValues(alpha: 0.07);
    const step = 28.0;
    for (double x = 0; x < size.width; x += step) {
      for (double y = 0; y < size.height; y += step) {
        canvas.drawCircle(Offset(x, y), 1.1, dotPaint);
      }
    }

    final linePaint = Paint()
      ..color = AppColors.violet.withValues(alpha: isDark ? 0.72 : 0.55)
      ..strokeWidth = 1.9
      ..style = PaintingStyle.stroke;

    final nodeFill = Paint()
      ..color = AppColors.violet
      ..style = PaintingStyle.fill;

    for (final srcTable in tables) {
      final srcRect = tableRects[srcTable.name];
      if (srcRect == null) continue;

      for (final fk in srcTable.foreignKeys) {
        final dstRect = tableRects[fk.toTable];
        if (dstRect == null) continue;

        final colIdx = srcTable.columns
            .indexWhere((c) => c.name == fk.fromColumn)
            .clamp(0, srcTable.columns.length);
        final srcY = srcRect.top + 48.0 + colIdx * 23.0;
        final dstY = dstRect.top + 48.0;

        final bool srcIsRightOfDst = srcRect.left >= dstRect.right - 10;
        final Offset start = srcIsRightOfDst
            ? Offset(srcRect.left, srcY)
            : Offset(srcRect.right, srcY);
        final Offset end = srcIsRightOfDst
            ? Offset(dstRect.right, dstY)
            : Offset(dstRect.left, dstY);

        final dx = (end.dx - start.dx).abs() * 0.5 + 24;
        final c1 = Offset(
          srcIsRightOfDst ? start.dx - dx : start.dx + dx,
          start.dy,
        );
        final c2 = Offset(
          srcIsRightOfDst ? end.dx + dx : end.dx - dx,
          end.dy,
        );

        final path = Path()
          ..moveTo(start.dx, start.dy)
          ..cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, end.dx, end.dy);

        canvas.drawPath(path, linePaint);
        canvas.drawCircle(start, 3.5, nodeFill);
        canvas.drawCircle(end, 4.2, nodeFill);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ErRelationshipPainter oldDelegate) {
    return oldDelegate.tables != tables || oldDelegate.isDark != isDark;
  }
}
