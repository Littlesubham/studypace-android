import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import '../models/study_models.dart';
import 'syllabus_parser.dart';

Future<Uint8List> buildRoutinePdfBytes({
  required StudyPlan plan,
  required BuiltSchedule schedule,
  required String lang,
  ByteData? customFontData,
}) async {
  pw.Font? bnFont;
  try {
    final fontBytes = customFontData ?? await rootBundle.load('assets/fonts/NotoSansBengali-Regular.ttf');
    bnFont = pw.Font.ttf(fontBytes);
  } catch (_) {
    bnFont = null;
  }

  final theme = bnFont != null
      ? pw.ThemeData.withFont(base: bnFont, bold: bnFont)
      : pw.ThemeData.base();

  final doc = pw.Document(theme: theme);
  final isBn = lang == 'bn';
  final accent = PdfColor.fromHex('#0f766e');
  final muted = PdfColor.fromHex('#4b5563');
  final border = PdfColor.fromHex('#d1d5db');
  final bgLight = PdfColor.fromHex('#f3f4f6');

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(28),
      header: (ctx) => pw.Container(
        padding: const pw.EdgeInsets.only(bottom: 10),
        margin: const pw.EdgeInsets.only(bottom: 14),
        decoration: pw.BoxDecoration(
          border: pw.Border(bottom: pw.BorderSide(color: accent, width: 1.8)),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    plan.bookTitle.isEmpty ? 'StudyPace Routine' : plan.bookTitle,
                    style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: accent),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    '${schedule.category.label(lang)}  |  ${schedule.priority.label(lang)}  |  ${schedule.totalPages} ${isBn ? 'পৃ.' : 'pages'}  |  ${plan.targetDays} ${isBn ? 'দিন' : 'days'}  |  ${plan.hoursPerDay}h/day',
                    style: pw.TextStyle(fontSize: 9.5, color: muted),
                  ),
                ],
              ),
            ),
            pw.Text('StudyPace', style: pw.TextStyle(fontSize: 10, color: muted)),
          ],
        ),
      ),
      footer: (ctx) => pw.Container(
        alignment: pw.Alignment.centerRight,
        margin: const pw.EdgeInsets.only(top: 10),
        child: pw.Text(
          'Page ${ctx.pageNumber} / ${ctx.pagesCount}',
          style: pw.TextStyle(fontSize: 8.5, color: muted),
        ),
      ),
      build: (ctx) {
        final widgets = <pw.Widget>[];
        for (final day in schedule.days) {
          if (day.tasks.isEmpty) continue;
          final times = day.sessions
              .where((b) => !b.isBreak)
              .map((b) => '${b.start}–${b.end}')
              .join('  •  ');

          widgets.add(
            pw.Container(
              margin: const pw.EdgeInsets.only(bottom: 10),
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: border, width: 0.8),
                borderRadius: pw.BorderRadius.circular(8),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: pw.BoxDecoration(
                      color: bgLight,
                      borderRadius: pw.BorderRadius.circular(4),
                    ),
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text(
                          '${isBn ? 'দিন' : 'Day'} ${day.dayNum}  (${formatDate(day.date, lang)})',
                          style: pw.TextStyle(fontSize: 10.5, fontWeight: pw.FontWeight.bold),
                        ),
                        pw.Text(
                          '${day.pages} ${isBn ? 'পৃ.' : 'pgs'}  ·  ${formatDuration(day.minutes, lang)}',
                          style: pw.TextStyle(fontSize: 9.5, color: muted),
                        ),
                      ],
                    ),
                  ),
                  pw.SizedBox(height: 6),
                  ...day.tasks.map((t) {
                    final done = plan.completedKeys.contains(t.taskKey);
                    final part = t.partNum != null
                        ? ' (${isBn ? 'পর্ব' : 'Part'} ${t.partNum}/${t.partTotal})'
                        : '';
                    return pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
                      child: pw.Row(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Container(
                            width: 9,
                            height: 9,
                            margin: const pw.EdgeInsets.only(top: 2, right: 6),
                            decoration: pw.BoxDecoration(
                              border: pw.Border.all(color: done ? accent : muted, width: 0.9),
                              color: done ? accent : null,
                            ),
                          ),
                          pw.Expanded(
                            child: pw.Text(
                              '${t.chapterTitle}$part',
                              style: const pw.TextStyle(fontSize: 9.5),
                            ),
                          ),
                          pw.SizedBox(width: 8),
                          pw.Text(
                            'p.${t.startPage}–${t.endPage} (${t.pages}p)',
                            style: pw.TextStyle(fontSize: 9, color: muted),
                          ),
                        ],
                      ),
                    );
                  }),
                  if (times.isNotEmpty) ...[
                    pw.SizedBox(height: 5),
                    pw.Text(
                      '${isBn ? 'সময়:' : 'Time:'} $times',
                      style: pw.TextStyle(fontSize: 8.5, color: accent),
                    ),
                  ],
                ],
              ),
            ),
          );
        }
        return widgets;
      },
    ),
  );

  return doc.save();
}

Future<void> exportAndSharePdf({
  required StudyPlan plan,
  required BuiltSchedule schedule,
  required String lang,
}) async {
  final pdfBytes = await buildRoutinePdfBytes(plan: plan, schedule: schedule, lang: lang);
  final dir = await getTemporaryDirectory();
  final safeName = (plan.bookTitle.isEmpty ? 'studypace-routine' : plan.bookTitle)
      .replaceAll(RegExp(r'[^a-zA-Z0-9_-]+'), '_')
      .replaceAll(RegExp(r'_+'), '_')
      .trim();
  final file = File('${dir.path}/${safeName.isEmpty ? 'studypace' : safeName}.pdf');
  await file.writeAsBytes(pdfBytes, flush: true);

  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path, mimeType: 'application/pdf')],
      subject: plan.bookTitle.isEmpty ? 'StudyPace Routine PDF' : '${plan.bookTitle} - Routine PDF',
    ),
  );
}
