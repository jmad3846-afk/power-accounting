import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class PdfService {
  static Future<pw.Font> _font() async =>
      pw.Font.ttf(await rootBundle.load('assets/fonts/Arial.ttf'));
  static final _fallback = [pw.Font.helvetica()];
  static Future<List<pw.Widget>> _centerHeader(Map<String, Object?> center, pw.Font font) async {
    final title = (center['name'] ?? 'إليون للمحاسبة').toString();
    final lines = [
      for (final key in ['phone1', 'phone2', 'tax', 'services'])
        if ('${center[key] ?? ''}'.trim().isNotEmpty) '${center[key]}',
    ];
    pw.Widget? logo;
    final imageData = '${center['logo_data'] ?? ''}'.trim();
    final path = '${center['logo'] ?? ''}'.trim();
    if (imageData.isNotEmpty) {
      try { logo = pw.Image(pw.MemoryImage(base64Decode(imageData)), width: 58, height: 58, fit: pw.BoxFit.contain); } catch (_) {}
    } else if (path.isNotEmpty) {
      try { logo = pw.Image(pw.MemoryImage(await File(path).readAsBytes()), width: 58, height: 58, fit: pw.BoxFit.contain); } catch (_) {}
    }
    return [
      pw.Row(mainAxisAlignment: pw.MainAxisAlignment.center, children: [if (logo != null) ...[logo, pw.SizedBox(width: 12)], pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [pw.Text(title, style: pw.TextStyle(font: font, fontSize: 18, fontWeight: pw.FontWeight.bold, letterSpacing: 0, fontFallback: _fallback)), if (lines.isNotEmpty) pw.Text(lines.join(' • '), textAlign: pw.TextAlign.center, style: pw.TextStyle(font: font, fontSize: 9, letterSpacing: 0, fontFallback: _fallback))])]),
      pw.SizedBox(height: 12),
    ];
  }
  static Future<void> _showPreview(
    BuildContext context,
    Uint8List bytes,
    String filename,
    String title,
  ) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => Dialog(
        insetPadding: const EdgeInsets.all(24),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          width: 1100,
          height: 820,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 12, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(title, style: Theme.of(dialogContext).textTheme.titleLarge),
                    ),
                    IconButton(
                      tooltip: 'إغلاق المعاينة',
                      onPressed: () => Navigator.pop(dialogContext),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: PdfPreview(
                  build: (_) async => bytes,
                  pdfFileName: filename,
                  initialPageFormat: PdfPageFormat.a4,
                  canChangePageFormat: false,
                  canChangeOrientation: false,
                  canDebug: false,
                  allowPrinting: true,
                  allowSharing: true,
                  maxPageWidth: 850,
                  padding: const EdgeInsets.all(16),
                  onError: (context, error) => Center(
                    child: Text('تعذر عرض المعاينة: $error'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Future<void> showStatementPreview(
    BuildContext context,
    String person,
    List<Map<String, Object?>> rows,
    {Map<String, Object?> center = const {}, Map<String, Object?> balances = const {}, Map<String, Object?> walletTotals = const {},}
  ) async {
    final doc = pw.Document();
    final font = await _font();
    final centerHeader = await _centerHeader(center, font);
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        theme: pw.ThemeData.withFont(base: font),
        textDirection: pw.TextDirection.rtl,
        build: (_) => [
          ...centerHeader,
          pw.Container(padding: const pw.EdgeInsets.all(12), decoration: pw.BoxDecoration(color: PdfColor.fromHex('#123B5D'), borderRadius: pw.BorderRadius.circular(8)), child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [pw.Text('كشف حساب', style: pw.TextStyle(font: font, fontSize: 20, color: PdfColors.white, fontWeight: pw.FontWeight.bold)), pw.Text(person, style: pw.TextStyle(font: font, fontSize: 15, color: PdfColors.white))])),
          pw.SizedBox(height: 18),
          if (balances.isNotEmpty) pw.Row(children: [
            _summaryCard('الرصيد ل.س', '${balances['balance_syp'] ?? 0}', font), pw.SizedBox(width: 8),
            _summaryCard('الرصيد USD', '${balances['balance_usd'] ?? 0}', font),
          ]),
          pw.SizedBox(height: 8),
          pw.Row(children: [
              _summaryCard('مدفوع عام • ل.س', '${walletTotals['GENERAL_SYP'] ?? 0}', font), pw.SizedBox(width: 5),
              _summaryCard('مدفوع عام • USD', '${walletTotals['GENERAL_USD'] ?? 0}', font), pw.SizedBox(width: 5),
              _summaryCard('مدفوع شام • ل.س', '${walletTotals['SHAM_SYP'] ?? 0}', font), pw.SizedBox(width: 5),
              _summaryCard('مدفوع شام • USD', '${walletTotals['SHAM_USD'] ?? 0}', font),
          ]),
          pw.SizedBox(height: 14),
          pw.Directionality(
            textDirection: pw.TextDirection.rtl,
            child: pw.Table.fromTextArray(
            headers: ['التاريخ', 'البيان والتفاصيل', 'المبلغ', 'العملة'],
            data: rows
                .map(
                  (r) => [
                    r['created_at'] ?? '',
                    r['memo'] ?? r['kind'] ?? '',
                    r['amount'] ?? r['total'] ?? '',
                    r['currency'] ?? '',
                  ],
                )
                .toList(),
            headerStyle: pw.TextStyle(font: font, fontSize: 10, color: PdfColors.white, fontWeight: pw.FontWeight.bold, letterSpacing: 0, fontFallback: _fallback),
            headerDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xff176B87)),
            cellStyle: pw.TextStyle(font: font, fontSize: 9, letterSpacing: 0, fontFallback: _fallback),
            cellAlignment: pw.Alignment.centerRight,
            border: pw.TableBorder(horizontalInside: pw.BorderSide(color: PdfColor.fromHex('#DCE5EB'), width: .5)),
            ),
          ),
          if (balances.isNotEmpty) ...[
            pw.SizedBox(height: 12),
            pw.Text('الأرصدة الحالية حسب العملة موضحة أعلاه.', style: pw.TextStyle(font: font, fontSize: 9, color: PdfColors.grey700, letterSpacing: 0, fontFallback: _fallback)),
          ],
        ],
      ),
    );
    await _showPreview(context, await doc.save(), 'كشف-$person.pdf', 'معاينة كشف الحساب • $person');
  }

  static pw.Widget _summaryCard(String label, String value, pw.Font font) => pw.Expanded(child: pw.Container(padding: const pw.EdgeInsets.all(10), decoration: pw.BoxDecoration(color: PdfColor.fromHex('#EEF4F7'), borderRadius: pw.BorderRadius.circular(6)), child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [pw.Text(label, style: pw.TextStyle(font: font, fontSize: 9, color: PdfColor.fromHex('#526575'))), pw.SizedBox(height: 4), pw.Text(value, style: pw.TextStyle(font: font, fontSize: 13, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('#123B5D')))])));

  static Future<void> showInvoicePreview(
    BuildContext context,
    Map<String, Object?> invoice,
    List<Map<String, Object?>> items,
    {Map<String, Object?> center = const {},}
  ) async {
    final doc = pw.Document();
    final font = await _font();
    final centerHeader = await _centerHeader(center, font);
    final paymentRows = (invoice['payments'] as List?)?.cast<Map<String, Object?>>() ?? const <Map<String, Object?>>[];
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        theme: pw.ThemeData.withFont(base: font),
        textDirection: pw.TextDirection.rtl,
        build: (_) => [
          ...centerHeader,
          pw.Text(
            'فاتورة ${invoice['kind']} رقم ${invoice['id']}',
            style: pw.TextStyle(
                font: font, fontSize: 20, fontWeight: pw.FontWeight.bold),
          ),
          pw.Text(
            'الشخص: ${invoice['name']}  •  التاريخ: ${invoice['created_at']}',
            style: pw.TextStyle(font: font, fontSize: 10, color: PdfColors.grey700, letterSpacing: 0, fontFallback: _fallback),
          ),
          pw.SizedBox(height: 8),
          pw.Container(padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8), decoration: pw.BoxDecoration(color: PdfColor.fromHex('#EEF4F7'), borderRadius: pw.BorderRadius.circular(6)), child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [pw.Text('الحالة: ${invoice['payment'] ?? 'نقدي'}', style: pw.TextStyle(font: font, fontSize: 10, letterSpacing: 0, fontFallback: _fallback)), pw.Text('المدفوع: ${invoice['first_payment'] ?? 0} ${invoice['currency']} • المتبقي: ${(invoice['total'] as num) - ((invoice['first_payment'] as num?) ?? 0)} ${invoice['currency']}', style: pw.TextStyle(font: font, fontSize: 10, letterSpacing: 0, fontFallback: _fallback))])),
          if (paymentRows.isNotEmpty) ...[
            pw.SizedBox(height: 10),
            pw.Text('تفاصيل الدفعة', style: pw.TextStyle(font: font, fontSize: 11, fontWeight: pw.FontWeight.bold, letterSpacing: 0, fontFallback: _fallback)),
            pw.Directionality(textDirection: pw.TextDirection.rtl, child: pw.Table.fromTextArray(
              headers: ['الصندوق', 'المدفوع بعملة الصندوق', 'المعادل بعملة الفاتورة', 'سعر الصرف'],
              data: paymentRows.map((p) {
                final wallet = '${p['wallet']}';
                final label = switch (wallet) { 'GENERAL_SYP' => 'عام — ليرة سورية', 'GENERAL_USD' => 'عام — دولار', 'SHAM_SYP' => 'شام كاش — ليرة سورية', 'SHAM_USD' => 'شام كاش — دولار', _ => wallet };
                final paidCurrency = wallet.endsWith('_USD') ? 'USD' : 'SYP';
                return [label, '${p['amount']} $paidCurrency', '${p['invoice_amount']} ${invoice['currency']}', p['exchange_rate'] ?? '—'];
              }).toList(),
              headerStyle: pw.TextStyle(font: font, fontSize: 9, color: PdfColors.white, fontWeight: pw.FontWeight.bold, letterSpacing: 0, fontFallback: _fallback),
              headerDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xff176B87)),
              cellStyle: pw.TextStyle(font: font, fontSize: 9, letterSpacing: 0, fontFallback: _fallback),
              cellAlignment: pw.Alignment.centerRight,
              border: pw.TableBorder(horizontalInside: pw.BorderSide(color: PdfColor.fromHex('#DCE5EB'), width: .5)),
            )),
          ],
          pw.SizedBox(height: 18),
          pw.Directionality(
            textDirection: pw.TextDirection.rtl,
            child: pw.Table.fromTextArray(
            headers: ['الإجمالي', 'السعر الإفرادي', 'الكمية', 'الوحدة', 'اسم المادة', 'م'],
            data: items
                .toList().asMap().entries.map((entry) { final x = entry.value; return [x['line_total'], x['unit_price'], x['quantity'], x['unit'], x['name'], entry.key + 1]; })
                .toList(),
            headerStyle: pw.TextStyle(font: font, fontSize: 10, color: PdfColors.white, fontWeight: pw.FontWeight.bold, letterSpacing: 0, fontFallback: _fallback),
            headerDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xff176B87)),
            cellStyle: pw.TextStyle(font: font, fontSize: 9, letterSpacing: 0, fontFallback: _fallback),
            cellAlignment: pw.Alignment.centerRight,
            border: pw.TableBorder(horizontalInside: pw.BorderSide(color: PdfColor.fromHex('#DCE5EB'), width: .5)),
            ),
          ),
          pw.SizedBox(height: 12),
          if ((invoice['discount'] as num? ?? 0) > 0)
            pw.Align(alignment: pw.Alignment.centerLeft, child: pw.Text('الخصم: ${invoice['discount']} ${invoice['currency']}', style: pw.TextStyle(font: font, letterSpacing: 0, fontFallback: _fallback))),
          pw.Container(alignment: pw.Alignment.centerLeft, padding: const pw.EdgeInsets.all(12), decoration: pw.BoxDecoration(color: PdfColor.fromHex('#123B5D'), borderRadius: pw.BorderRadius.circular(7)), child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
            pw.Text('الإجمالي: ${invoice['total']} ${invoice['currency']}', style: pw.TextStyle(font: font, color: PdfColors.white, fontSize: 15, fontWeight: pw.FontWeight.bold, letterSpacing: 0, fontFallback: _fallback)),
            if ((invoice['first_payment'] as num? ?? 0) > 0) pw.Text('المتبقي: ${(invoice['total'] as num) - (invoice['first_payment'] as num)} ${invoice['currency']}', style: pw.TextStyle(font: font, color: PdfColors.white, fontSize: 11, letterSpacing: 0, fontFallback: _fallback)),
          ])),
        ],
      ),
    );
    await _showPreview(context, await doc.save(), 'فاتورة-${invoice['id']}.pdf', 'معاينة الفاتورة');
  }
}
