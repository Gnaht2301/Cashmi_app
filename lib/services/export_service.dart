import 'dart:io';
import 'package:excel/excel.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:intl/intl.dart';

class ExportService {
  static final _vndFmt = NumberFormat('#,###', 'vi_VN');
  static final _dateFmt = DateFormat('dd/MM/yyyy');
  static final _dtFmt   = DateFormat('dd/MM/yyyy HH:mm');

  // ══════════════════════════════════════════════════════════
  // EXCEL — Full formatting with colors, borders, column widths
  // ══════════════════════════════════════════════════════════
  static Future<void> exportExcel({
    required String monthLabel,
    required double totalIncome,
    required double totalExpense,
    required List<Map<String, dynamic>> transactions,
    Map<String, double> categoryBreakdown = const {},
  }) async {
    final excel = Excel.createExcel();
    final net   = totalIncome - totalExpense;

    // ── SHEET 1: Tóm tắt ──────────────────────────────────
    _buildSummarySheet(excel, monthLabel, totalIncome, totalExpense, net);

    // ── SHEET 2: Danh mục ─────────────────────────────────
    if (categoryBreakdown.isNotEmpty) {
      _buildCategorySheet(excel, categoryBreakdown, totalExpense);
    }

    // ── SHEET 3: Giao dịch ────────────────────────────────
    _buildTransactionSheet(excel, transactions, totalIncome, totalExpense);

    // Remove default empty sheet
    excel.delete('Sheet1');

    final dir  = await getTemporaryDirectory();
    final file = File('${dir.path}/Cashmi_BaoCao_$monthLabel.xlsx');
    await file.writeAsBytes(excel.encode()!);
    await Share.shareXFiles(
      [XFile(file.path)],
      text: '📊 Báo cáo tài chính Cashmi – Tháng $monthLabel',
    );
  }

  // ── Sheet 1: Tóm tắt ──────────────────────────────────
  static void _buildSummarySheet(Excel excel, String monthLabel,
      double income, double expense, double net) {
    final s = excel['Tóm tắt'];
    int row = 0;

    // Set column widths
    // excel.setColumnWidth(name, 0, 30);  // not in excel ^4.0.2
    // excel.setColumnWidth(name, 1, 22);  // not in excel ^4.0.2

    // ── Row 0: App title (merged) ───────────────────────
    _writeCell(s, row, 0, 'CASHMI – BÁO CÁO TÀI CHÍNH',
        bg: '4F46E5', fc: 'FFFFFF', bold: true, fontSize: 14,
        halign: HorizontalAlign.Center);
    _writeCell(s, row, 1, '',  bg: '4F46E5');
    s.merge(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row),
        CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: row));
    // excel.setRowHeight(name, row, 32);  // not in excel ^4.0.2
    row++;

    // ── Row 1: Month subtitle ──────────────────────────
    _writeCell(s, row, 0, 'Tháng $monthLabel',
        bg: '6366F1', fc: 'FFFFFF', bold: true, fontSize: 12,
        halign: HorizontalAlign.Center);
    _writeCell(s, row, 1, '',  bg: '6366F1');
    s.merge(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row),
        CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: row));
    // excel.setRowHeight(name, row, 26);  // not in excel ^4.0.2
    row++;

    // ── Row 2: blank ───────────────────────────────────
    row++;

    // ── Rows 3–5: Summary data ─────────────────────────
    final summaryRows = [
      ['💰 Tổng thu nhập', income,    'C6EFCE', '276221'],
      ['💸 Tổng chi tiêu', expense,   'FFDDC1', '9C3516'],
      [net >= 0 ? '✅ Tiết kiệm' : '⚠️ Thiếu hụt', net,
        net >= 0 ? 'DDEEFF' : 'FFEECC',
        net >= 0 ? '1A4A8A' : '8A4A00'],
    ];
    for (final r in summaryRows) {
      _writeCell(s, row, 0, r[0] as String,
          bg: r[2] as String, fc: r[3] as String, bold: true, fontSize: 11);
      _writeCurrencyCell(s, row, 1, r[1] as double,
          bg: r[2] as String, fc: r[3] as String, bold: true);
      // excel.setRowHeight(name, row, 28);  // not in excel ^4.0.2
      row++;
    }

    row++; // blank

    // ── Savingsrate row ────────────────────────────────
    if (income > 0) {
      final rate = (net / income * 100);
      _writeCell(s, row, 0, '📈 Tỉ lệ tiết kiệm', bold: true);
      _writeCell(s, row, 1, '${rate.toStringAsFixed(1)}%',
          fc: rate >= 0 ? '276221' : '9C3516', bold: true,
          halign: HorizontalAlign.Right);
      row++;
    }

    // ── Transaction count ──────────────────────────────
    // (passed in category count as proxy)


    row++; // blank

    // ── Exported at ────────────────────────────────────
    _writeCell(s, row, 0, 'Xuất lúc', fc: '9CA3AF', fontSize: 9);
    _writeCell(s, row, 1, _dtFmt.format(DateTime.now()),
        fc: '9CA3AF', fontSize: 9, halign: HorizontalAlign.Right);
    row++;
    _writeCell(s, row, 0, 'Tạo bởi ứng dụng Cashmi', fc: '9CA3AF', fontSize: 9);
  }

  // ── Sheet 2: Danh mục ─────────────────────────────────
  static void _buildCategorySheet(Excel excel,
      Map<String, double> cats, double totalExpense) {
    final s    = excel['Danh mục'];
    int row    = 0;

    // excel.setColumnWidth(name, 0, 24);  // not in excel ^4.0.2
    // excel.setColumnWidth(name, 1, 20);  // not in excel ^4.0.2
    // excel.setColumnWidth(name, 2, 12);  // not in excel ^4.0.2
    // excel.setColumnWidth(name, 3, 24);  // not in excel ^4.0.2

    // Title
    _writeCell(s, row, 0, 'PHÂN TÍCH DANH MỤC CHI TIÊU',
        bg: '4F46E5', fc: 'FFFFFF', bold: true, fontSize: 13,
        halign: HorizontalAlign.Center);
    for (int c = 1; c <= 3; c++) _writeCell(s, row, c, '', bg: '4F46E5');
    s.merge(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row),
        CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: row));
    // excel.setRowHeight(name, row, 30);  // not in excel ^4.0.2
    row++;
    row++; // blank

    // Header
    _writeCell(s, row, 0, 'Danh mục',     bg: 'E8EAF6', fc: '1A237E', bold: true);
    _writeCell(s, row, 1, 'Số tiền (VNĐ)', bg: 'E8EAF6', fc: '1A237E', bold: true, halign: HorizontalAlign.Right);
    _writeCell(s, row, 2, 'Tỉ lệ (%)',    bg: 'E8EAF6', fc: '1A237E', bold: true, halign: HorizontalAlign.Right);
    _writeCell(s, row, 3, 'Biểu đồ cột',  bg: 'E8EAF6', fc: '1A237E', bold: true);
    // excel.setRowHeight(name, row, 22);  // not in excel ^4.0.2
    row++;

    // Data rows — alternate row colors
    final sorted = cats.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final maxVal = sorted.isEmpty ? 1.0 : sorted.first.value;
    bool alt = false;
    for (final e in sorted) {
      final pct      = totalExpense > 0 ? e.value / totalExpense * 100 : 0.0;
      final barLen   = maxVal > 0 ? (e.value / maxVal * 20).round() : 0;
      final barStr   = '█' * barLen;
      final rowBg    = alt ? 'F8F9FF' : 'FFFFFF';

      _writeCell(s, row, 0, e.key, bg: rowBg, bold: false);
      _writeCurrencyCell(s, row, 1, e.value, bg: rowBg);
      _writeCell(s, row, 2, '${pct.toStringAsFixed(1)}%',
          bg: rowBg, halign: HorizontalAlign.Right,
          fc: pct >= 30 ? 'C0392B' : pct >= 15 ? 'E67E22' : '27AE60');
      _writeCell(s, row, 3, barStr,
          bg: rowBg, fc: '6366F1', fontSize: 8);
      // excel.setRowHeight(name, row, 20);  // not in excel ^4.0.2
      row++;
      alt = !alt;
    }

    row++; // blank

    // Total row
    _writeCell(s, row, 0, 'Tổng cộng', bg: 'E8EAF6', bold: true, fc: '1A237E');
    _writeCurrencyCell(s, row, 1, totalExpense, bg: 'E8EAF6', bold: true);
    _writeCell(s, row, 2, '100%', bg: 'E8EAF6', bold: true, halign: HorizontalAlign.Right);
    _writeCell(s, row, 3, '', bg: 'E8EAF6');
  }

  // ── Sheet 3: Giao dịch ────────────────────────────────
  static void _buildTransactionSheet(Excel excel,
      List<Map<String, dynamic>> txs, double income, double expense) {
    final s    = excel['Giao dịch'];
    int row    = 0;

    // excel.setColumnWidth(name, 0, 14);  // Ngày  // not in excel ^4.0.2
    // excel.setColumnWidth(name, 1, 12);  // Loại  // not in excel ^4.0.2
    // excel.setColumnWidth(name, 2, 20);  // Danh mục  // not in excel ^4.0.2
    // excel.setColumnWidth(name, 3, 28);  // Ghi chú  // not in excel ^4.0.2
    // excel.setColumnWidth(name, 4, 20);  // Ví  // not in excel ^4.0.2
    // excel.setColumnWidth(name, 5, 18);  // Số tiền  // not in excel ^4.0.2

    // Title row
    _writeCell(s, row, 0, 'CHI TIẾT GIAO DỊCH',
        bg: '1F2937', fc: 'FFFFFF', bold: true, fontSize: 13,
        halign: HorizontalAlign.Center);
    for (int c = 1; c <= 5; c++) _writeCell(s, row, c, '', bg: '1F2937');
    s.merge(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row),
        CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: row));
    // excel.setRowHeight(name, row, 30);  // not in excel ^4.0.2
    row++;

    // Sub-header: summary
    _writeCell(s, row, 0, '📥 Thu: ${_vndFmt.format(income)} VNĐ   |   📤 Chi: ${_vndFmt.format(expense)} VNĐ   |   📋 ${txs.length} giao dịch',
        bg: 'F3F4F6', fc: '374151', fontSize: 10,
        halign: HorizontalAlign.Center);
    for (int c = 1; c <= 5; c++) _writeCell(s, row, c, '', bg: 'F3F4F6');
    s.merge(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row),
        CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: row));
    row++;
    row++; // blank

    // Column headers
    final headers = ['Ngày', 'Loại', 'Danh mục', 'Ghi chú', 'Ví', 'Số tiền (VNĐ)'];
    for (int i = 0; i < headers.length; i++) {
      _writeCell(s, row, i, headers[i],
          bg: '4F46E5', fc: 'FFFFFF', bold: true, fontSize: 10,
          halign: i == 5 ? HorizontalAlign.Right : HorizontalAlign.Left);
    }
    // excel.setRowHeight(name, row, 24);  // not in excel ^4.0.2
    row++;

    // Sort transactions by date descending
    final sorted = List<Map<String, dynamic>>.from(txs);
    sorted.sort((a, b) {
      try {
        final da = (a['date'] as dynamic).toDate() as DateTime;
        final db = (b['date'] as dynamic).toDate() as DateTime;
        return db.compareTo(da);
      } catch (_) { return 0; }
    });

    // Data rows
    bool alt = false;
    double runningTotal = 0;
    for (final tx in sorted) {
      final isIncome = tx['type'] == 'income';
      final amt = (tx['amount'] as num).toDouble();
      runningTotal += isIncome ? amt : -amt;

      DateTime? date;
      try { date = (tx['date'] as dynamic).toDate(); } catch (_) {}

      final rowBg = alt ? 'F9FAFB' : 'FFFFFF';
      final typeBg = isIncome ? 'DCFCE7' : 'FEE2E2';
      final typeColor = isIncome ? '166534' : '991B1B';
      final amtColor  = isIncome ? '166534' : '991B1B';

      _writeCell(s, row, 0, date != null ? _dateFmt.format(date) : '-',
          bg: rowBg, fontSize: 9);
      _writeCell(s, row, 1, isIncome ? '▲ Thu' : '▼ Chi',
          bg: typeBg, fc: typeColor, bold: true, fontSize: 9,
          halign: HorizontalAlign.Center);
      _writeCell(s, row, 2, tx['category'] as String? ?? '',
          bg: rowBg, fontSize: 9);
      _writeCell(s, row, 3, tx['note'] as String? ?? '',
          bg: rowBg, fc: '6B7280', fontSize: 9);
      _writeCell(s, row, 4, tx['walletName'] as String? ?? '',
          bg: rowBg, fc: '6366F1', fontSize: 9);
      _writeCurrencyCell(s, row, 5, amt,
          bg: rowBg, fc: amtColor, bold: true, fontSize: 9,
          prefix: isIncome ? '+' : '-');
      // excel.setRowHeight(name, row, 18);  // not in excel ^4.0.2
      row++;
      alt = !alt;
    }

    row++; // blank

    // Footer totals
    _writeCell(s, row, 0, 'TỔNG KẾT', bg: '1F2937', fc: 'FFFFFF', bold: true);
    for (int c = 1; c <= 4; c++) _writeCell(s, row, c, '', bg: '1F2937');
    _writeCurrencyCell(s, row, 5, runningTotal,
        bg: runningTotal >= 0 ? 'DCFCE7' : 'FEE2E2',
        fc: runningTotal >= 0 ? '166534' : '991B1B',
        bold: true, prefix: runningTotal >= 0 ? '+' : '');
    // excel.setRowHeight(name, row, 24);  // not in excel ^4.0.2
  }

  // ── Cell helpers ──────────────────────────────────────
  static void _writeCell(Sheet s, int row, int col, String value, {
    String? bg, String? fc,
    bool bold = false, double fontSize = 10,
    HorizontalAlign halign = HorizontalAlign.Left,
  }) {
    final cell = s.cell(CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row));
    cell.value = TextCellValue(value);
    cell.cellStyle = CellStyle(
      backgroundColorHex: bg != null ? ExcelColor.fromHexString('#$bg') : ExcelColor.fromHexString('#FFFFFF'),
      fontColorHex:       fc != null ? ExcelColor.fromHexString('#$fc') : ExcelColor.fromHexString('#000000'),
      bold:               bold,
      fontSize:           fontSize.round(),
      horizontalAlign:    halign,
      verticalAlign:      VerticalAlign.Center,
      fontFamily:         getFontFamily(FontFamily.Calibri),
    );
  }

  static void _writeCurrencyCell(Sheet s, int row, int col, double value, {
    String? bg, String? fc,
    bool bold = false, double fontSize = 10,
    String prefix = '',
  }) {
    final cell = s.cell(CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row));
    cell.value = TextCellValue('$prefix${_vndFmt.format(value.abs())}');
    cell.cellStyle = CellStyle(
      backgroundColorHex: bg != null ? ExcelColor.fromHexString('#$bg') : ExcelColor.fromHexString('#FFFFFF'),
      fontColorHex:       fc != null ? ExcelColor.fromHexString('#$fc') : ExcelColor.fromHexString('#000000'),
      bold:               bold,
      fontSize:           fontSize.round(),
      horizontalAlign:    HorizontalAlign.Right,
      verticalAlign:      VerticalAlign.Center,
      fontFamily:         getFontFamily(FontFamily.Calibri),
    );
  }

  // ══════════════════════════════════════════════════════════
  // PDF
  // ══════════════════════════════════════════════════════════
  static Future<void> exportPDF({
    required String monthLabel,
    required double totalIncome,
    required double totalExpense,
    required List<Map<String, dynamic>> transactions,
    Map<String, double> categoryBreakdown = const {},
  }) async {
    final pdf  = pw.Document();
    final net  = totalIncome - totalExpense;
    final sorted = categoryBreakdown.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    pdf.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(40),
      build: (ctx) => [
        // Header
        pw.Container(
          padding: const pw.EdgeInsets.all(20),
          decoration: pw.BoxDecoration(
            gradient: pw.LinearGradient(colors: [PdfColor.fromHex("4F46E5"), PdfColor.fromHex("7C3AED")]),
            borderRadius: pw.BorderRadius.circular(12),
          ),
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text('CASHMI', style: pw.TextStyle(color: PdfColors.white, fontSize: 10, letterSpacing: 3)),
            pw.SizedBox(height: 6),
            pw.Text('Báo cáo tài chính – Tháng $monthLabel',
                style: pw.TextStyle(color: PdfColors.white, fontSize: 20, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 4),
            pw.Text('Xuất lúc: ${_dtFmt.format(DateTime.now())}',
                style: pw.TextStyle(color: PdfColor(1, 1, 1, 0.7), fontSize: 9)),
          ]),
        ),
        pw.SizedBox(height: 20),

        // Summary boxes
        pw.Row(children: [
          _pdfBox('💰 Tổng thu', '+${_vndFmt.format(totalIncome)} ₫', PdfColor.fromHex('059669')),
          pw.SizedBox(width: 10),
          _pdfBox('💸 Tổng chi', '-${_vndFmt.format(totalExpense)} ₫', PdfColor.fromHex('DC2626')),
          pw.SizedBox(width: 10),
          _pdfBox(net >= 0 ? '✅ Tiết kiệm' : '⚠️ Thiếu hụt',
              '${net >= 0 ? '+' : '-'}${_vndFmt.format(net.abs())} ₫',
              net >= 0 ? PdfColor.fromHex('4F46E5') : PdfColor.fromHex('D97706')),
        ]),
        pw.SizedBox(height: 20),

        // Category breakdown
        if (sorted.isNotEmpty) ...[
          _pdfSectionTitle('Phân tích danh mục chi tiêu'),
          pw.SizedBox(height: 8),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColor(0.75, 0.75, 0.75), width: 0.5),
            columnWidths: {
              0: const pw.FlexColumnWidth(3),
              1: const pw.FlexColumnWidth(2.5),
              2: const pw.FlexColumnWidth(1.5),
              3: const pw.FlexColumnWidth(3),
            },
            children: [
              pw.TableRow(
                decoration: pw.BoxDecoration(color: PdfColor.fromHex('EEF2FF')),
                children: [
                  _pdfCell('Danh mục', bold: true),
                  _pdfCell('Số tiền', bold: true),
                  _pdfCell('Tỉ lệ', bold: true),
                  _pdfCell('Biểu đồ', bold: true),
                ],
              ),
              ...sorted.asMap().entries.map((entry) {
                final i = entry.key;
                final e = entry.value;
                final pct = totalExpense > 0 ? e.value / totalExpense * 100 : 0.0;
                final bar = '█' * (pct / 5).round();
                return pw.TableRow(
                  decoration: pw.BoxDecoration(color: i.isOdd ? PdfColor.fromHex('F9FAFB') : PdfColors.white),
                  children: [
                    _pdfCell(e.key),
                    _pdfCell('${_vndFmt.format(e.value)} ₫', align: pw.TextAlign.right),
                    _pdfCell('${pct.toStringAsFixed(1)}%', align: pw.TextAlign.right,
                        color: pct >= 30 ? PdfColor.fromHex('DC2626') : pct >= 15 ? PdfColor.fromHex('D97706') : PdfColor.fromHex('059669')),
                    _pdfCell(bar, color: PdfColor.fromHex('6366F1')),
                  ],
                );
              }),
            ],
          ),
          pw.SizedBox(height: 20),
        ],

        // Transaction table
        _pdfSectionTitle('Chi tiết giao dịch (${transactions.length} giao dịch)'),
        pw.SizedBox(height: 8),
        if (transactions.isEmpty)
          pw.Text('Không có giao dịch nào.', style: pw.TextStyle(color: PdfColor(0.38, 0.38, 0.38)))
        else
          pw.Table(
            border: pw.TableBorder.all(color: PdfColor(0.75, 0.75, 0.75), width: 0.5),
            columnWidths: {
              0: const pw.FlexColumnWidth(1.8),
              1: const pw.FlexColumnWidth(1.2),
              2: const pw.FlexColumnWidth(2),
              3: const pw.FlexColumnWidth(2.5),
              4: const pw.FlexColumnWidth(2),
            },
            children: [
              pw.TableRow(
                decoration: pw.BoxDecoration(color: PdfColor.fromHex('1F2937')),
                children: [
                  _pdfCell('Ngày', bold: true, color: PdfColors.white),
                  _pdfCell('Loại', bold: true, color: PdfColors.white),
                  _pdfCell('Danh mục', bold: true, color: PdfColors.white),
                  _pdfCell('Ghi chú', bold: true, color: PdfColors.white),
                  _pdfCell('Số tiền', bold: true, color: PdfColors.white, align: pw.TextAlign.right),
                ],
              ),
              ...transactions.asMap().entries.map((entry) {
                final i  = entry.key;
                final tx = entry.value;
                final isIncome = tx['type'] == 'income';
                final amt = (tx['amount'] as num).toDouble();
                DateTime? date;
                try { date = (tx['date'] as dynamic).toDate(); } catch (_) {}
                return pw.TableRow(
                  decoration: pw.BoxDecoration(color: i.isOdd ? PdfColor.fromHex('F9FAFB') : PdfColors.white),
                  children: [
                    _pdfCell(date != null ? _dateFmt.format(date) : '-'),
                    _pdfCell(isIncome ? '▲ Thu' : '▼ Chi',
                        color: isIncome ? PdfColor.fromHex('059669') : PdfColor.fromHex('DC2626'),
                        bold: true),
                    _pdfCell(tx['category'] as String? ?? ''),
                    _pdfCell(tx['note'] as String? ?? '', color: PdfColor(0.27, 0.33, 0.39)),
                    _pdfCell('${isIncome ? '+' : '-'}${_vndFmt.format(amt)} ₫',
                        color: isIncome ? PdfColor.fromHex('059669') : PdfColor.fromHex('DC2626'),
                        bold: true, align: pw.TextAlign.right),
                  ],
                );
              }),
            ],
          ),
        pw.SizedBox(height: 30),
        pw.Center(
          child: pw.Text('Tạo bởi Cashmi • Quản lý tài chính thông minh',
              style: pw.TextStyle(color: PdfColor(0.62, 0.62, 0.62), fontSize: 9)),
        ),
      ],
    ));

    final dir  = await getTemporaryDirectory();
    final file = File('${dir.path}/Cashmi_BaoCao_$monthLabel.pdf');
    await file.writeAsBytes(await pdf.save());
    await Share.shareXFiles(
      [XFile(file.path)],
      text: '📄 Báo cáo tài chính Cashmi – Tháng $monthLabel',
    );
  }

  // ── CSV ──────────────────────────────────────────────────
  static Future<void> exportCSV({
    required String monthLabel,
    required List<Map<String, dynamic>> transactions,
  }) async {
    final buf = StringBuffer();
    // BOM for Excel UTF-8 support
    buf.write('\uFEFF');
    buf.writeln('Ngày,Loại,Danh mục,Ghi chú,Ví,Số tiền (VNĐ)');
    for (final t in transactions) {
      DateTime? date;
      try { date = (t['date'] as dynamic).toDate(); } catch (_) {}
      buf.writeln([
        date != null ? _dateFmt.format(date) : '',
        t['type'] == 'income' ? 'Thu nhập' : 'Chi tiêu',
        _csv(t['category'] as String? ?? ''),
        _csv(t['note']     as String? ?? ''),
        _csv(t['walletName'] as String? ?? ''),
        (t['amount'] as num).toDouble().toStringAsFixed(0),
      ].join(','));
    }
    final dir  = await getTemporaryDirectory();
    final file = File('${dir.path}/Cashmi_$monthLabel.csv');
    await file.writeAsString(buf.toString());
    await Share.shareXFiles(
      [XFile(file.path)],
      text: '📋 Dữ liệu CSV Cashmi – Tháng $monthLabel',
    );
  }

  // ── PDF helpers ──────────────────────────────────────
  static pw.Widget _pdfBox(String label, String value, PdfColor color) =>
      pw.Expanded(
        child: pw.Container(
          padding: const pw.EdgeInsets.all(14),
          decoration: pw.BoxDecoration(color: color, borderRadius: pw.BorderRadius.circular(8)),
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text(label, style: pw.TextStyle(color: PdfColor(1, 1, 1, 0.7), fontSize: 8)),
            pw.SizedBox(height: 5),
            pw.Text(value,
                style: pw.TextStyle(color: PdfColors.white, fontSize: 10, fontWeight: pw.FontWeight.bold)),
          ]),
        ),
      );

  static pw.Widget _pdfSectionTitle(String title) => pw.Container(
    padding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 8),
    decoration: pw.BoxDecoration(
      color: PdfColor.fromHex('EEF2FF'),
      borderRadius: pw.BorderRadius.circular(4),
    ),
    child: pw.Text(title,
        style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold,
            color: PdfColor.fromHex('312E81'))),
  );

  static pw.Widget _pdfCell(String text, {
    bool bold = false,
    PdfColor? color,
    pw.TextAlign align = pw.TextAlign.left,
  }) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(horizontal: 7, vertical: 5),
    child: pw.Text(text,
        textAlign: align,
        style: pw.TextStyle(
          fontSize: 8.5,
          fontWeight: bold ? pw.FontWeight.bold : null,
          color: color ?? PdfColor.fromHex('374151'),
        )),
  );

  static String _csv(String s) =>
      (s.contains(',') || s.contains('"') || s.contains('\n'))
          ? '"${s.replaceAll('"', '""')}"'
          : s;
}