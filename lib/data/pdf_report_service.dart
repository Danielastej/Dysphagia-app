import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class PdfReportService {
  static final PdfColor _primary = PdfColor.fromHex('#00695c');
  static final PdfColor _primaryLight = PdfColor.fromHex('#e0f2f1');
  static final PdfColor _primaryBorder = PdfColor.fromHex('#80cbc4');
  static final PdfColor _textMain = PdfColor.fromHex('#1f2937');
  static final PdfColor _textMuted = PdfColor.fromHex('#52606d');
  static final PdfColor _borderLight = PdfColor.fromHex('#e5e7eb');

  /// Vygeneruje pseudonymizovanou souhrnnou PDF zprávu z relací pacienta
  static Future<Uint8List> generateReportPdf({
    required String patientId,
    required List sessions,
  }) async {
    final fontRegular = await PdfGoogleFonts.robotoRegular();
    final fontBold = await PdfGoogleFonts.robotoBold();

    final pdf = pw.Document(
      theme: pw.ThemeData.withFont(
        base: fontRegular,
        bold: fontBold,
      ),
    );

    // 1. Seskupení relací po dnech (nejlepší průchod dne = maximum)
    final Map<String, double> bestAdherenceByDate = {};
    final Map<String, List> sessionsByDate = {};

    for (final s in sessions) {
      final dateStr = s['date'] as String? ?? '';
      if (dateStr.isEmpty) continue;

      final adherence =
          (s['overallAdherencePercent'] as num?)?.toDouble() ?? 0.0;
      final currentBest = bestAdherenceByDate[dateStr];
      if (currentBest == null || adherence > currentBest) {
        bestAdherenceByDate[dateStr] = adherence;
      }

      sessionsByDate.putIfAbsent(dateStr, () => []).add(s);
    }

    // Seřazení dnů vzestupně
    final sortedDates = bestAdherenceByDate.keys.toList()..sort();

    // Celkové období a průměrné plnění plánu
    String overallPeriod = 'Bez záznamů';
    double overallAdherence = 0.0;

    if (sortedDates.isNotEmpty) {
      overallPeriod =
      '${_formatDateCz(sortedDates.first)} – ${_formatDateCz(sortedDates.last)}';
      final sum = bestAdherenceByDate.values.reduce((a, b) => a + b);
      overallAdherence = sum / bestAdherenceByDate.length;
    }

    final now = DateTime.now();
    final generatedAt =
        '${now.day}. ${now.month}. ${now.year} ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    // Body pro celkový graf přes celé období rehabilitace
    final List<double?> overallValues =
    sortedDates.map((d) => bestAdherenceByDate[d]).toList();
    final List<String> overallLabels = sortedDates.map((d) {
      final dt = DateTime.tryParse(d);
      return dt != null ? '${dt.day}.${dt.month}.' : d;
    }).toList();

    // 2. Rozdělení dat do jednotlivých týdnů (Po–Ne)
    final List<_WeekReportData> weeks =
    _groupIntoWeeks(sortedDates, bestAdherenceByDate, sessionsByDate);

    // 3. Sestavení vícestránkového A4 PDF dokumentu
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        footer: (context) => pw.Container(
          padding: const pw.EdgeInsets.only(top: 8),
          decoration: pw.BoxDecoration(
            border: pw.Border(top: pw.BorderSide(color: _borderLight)),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Záznam vygenerován aplikací Dysphagia App.',
                style: pw.TextStyle(fontSize: 8.5, color: _textMuted),
              ),
              pw.Text(
                'Strana ${context.pageNumber} z ${context.pagesCount}',
                style: pw.TextStyle(fontSize: 8.5, color: _textMuted),
              ),
            ],
          ),
        ),
        build: (context) => [
          // HLAVIČKA DOKUMENTU
          pw.Container(
            padding: const pw.EdgeInsets.only(bottom: 10),
            decoration: pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(color: _primary, width: 2.5),
              ),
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
                        'Souhrnná zpráva',
                        style: pw.TextStyle(
                          fontSize: 17,
                          fontWeight: pw.FontWeight.bold,
                          color: _primary,
                        ),
                      ),
                      pw.SizedBox(height: 3),
                      pw.Text(
                        'Přehled plnění cvičebního plánu v aplikaci',
                        style: pw.TextStyle(fontSize: 10, color: _textMuted),
                      ),
                    ],
                  ),
                ),
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: pw.BoxDecoration(
                    color: _primaryLight,
                    border: pw.Border.all(color: _primaryBorder),
                    borderRadius: pw.BorderRadius.circular(6),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      _metaRow('ID pacienta: ', patientId),
                      pw.SizedBox(height: 2),
                      _metaRow('Sledované období: ', overallPeriod),
                      pw.SizedBox(height: 2),
                      _metaRow('Vygenerováno: ', generatedAt),
                    ],
                  ),
                ),
              ],
            ),
          ),

          pw.SizedBox(height: 16),

          // SOUHRN ZA CELÉ OBDOBÍ REHABILITACE
          pw.Text(
            'Souhrn za celé období rehabilitace',
            style: pw.TextStyle(
              fontSize: 13.5,
              fontWeight: pw.FontWeight.bold,
              color: _primary,
            ),
          ),
          pw.SizedBox(height: 8),

          // Hlavní ukazatel: Celkové plnění cvičebního plánu
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: pw.BoxDecoration(
              color: _primaryLight,
              border: pw.Border.all(color: _primaryBorder, width: 1.2),
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'Celkové plnění cvičebního plánu',
                      style: pw.TextStyle(
                        fontSize: 12,
                        fontWeight: pw.FontWeight.bold,
                        color: _textMain,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'Průměr z nejlepších denních průchodů za celé sledované období',
                      style: pw.TextStyle(fontSize: 9.5, color: _textMuted),
                    ),
                  ],
                ),
                pw.Text(
                  '${overallAdherence.toStringAsFixed(1)} %',
                  style: pw.TextStyle(
                    fontSize: 22,
                    fontWeight: pw.FontWeight.bold,
                    color: _primary,
                  ),
                ),
              ],
            ),
          ),

          pw.SizedBox(height: 12),

          // Graf vývoje přes celé období rehabilitace (čistá křivka bez popisků nad body)
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: _borderLight),
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'Vývoj plnění cvičebního plánu v průběhu celé rehabilitace',
                      style: pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                        color: _textMuted,
                      ),
                    ),
                    pw.Text(
                      '— Plnění plánu (%)',
                      style: pw.TextStyle(
                        fontSize: 9.5,
                        fontWeight: pw.FontWeight.bold,
                        color: _primary,
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 8),
                _buildLineChart(
                  values: overallValues,
                  xLabels: overallLabels,
                  height: 135,
                ),
              ],
            ),
          ),

          pw.SizedBox(height: 16),

          // JEDNOTLIVÉ TÝDNY V RÁMEČCÍCH
          if (weeks.isEmpty)
            pw.Text(
              'Pacient zatím nemá zaznamenány žádné rehabilitační relace.',
              style: pw.TextStyle(fontSize: 11, color: _textMuted),
            )
          else
            ...weeks.map((week) => _buildWeekCard(week)),
        ],
      ),
    );

    return pdf.save();
  }

  /// Vykreslí jeden týdenní rámeček: nadpis, odznaky, graf Po–Ne a tabulku relací
  static pw.Widget _buildWeekCard(_WeekReportData week) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 14),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: _primaryBorder, width: 1.2),
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          // Hlavička týdenního rámečku
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: pw.BoxDecoration(
              color: _primaryLight,
              borderRadius: const pw.BorderRadius.only(
                topLeft: pw.Radius.circular(7),
                topRight: pw.Radius.circular(7),
              ),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'Průběh rehabilitace v týdnu ${week.weekLabel}',
                  style: pw.TextStyle(
                    fontSize: 11.5,
                    fontWeight: pw.FontWeight.bold,
                    color: _primary,
                  ),
                ),
                pw.Row(
                  children: [
                    _badge('Plnění: ${week.avgAdherence.toStringAsFixed(1)} %'),
                    pw.SizedBox(width: 6),
                    _badge('Aktivní dny: ${week.activeDays} / 7'),
                    pw.SizedBox(width: 6),
                    _badge('Čas: ${_formatTime(week.totalSeconds)}'),
                  ],
                ),
              ],
            ),
          ),

          // Tělo týdenního rámečku: graf Po–Ne + tabulka
          pw.Padding(
            padding: const pw.EdgeInsets.all(10),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'Aktivita v týdnu (Po–Ne)',
                  style: pw.TextStyle(
                    fontSize: 9.5,
                    fontWeight: pw.FontWeight.bold,
                    color: _textMuted,
                  ),
                ),
                pw.SizedBox(height: 6),
                _buildLineChart(
                  values: week.dailyValues,
                  xLabels: const ['Po', 'Út', 'St', 'Čt', 'Pá', 'So', 'Ne'],
                  height: 115,
                ),
                pw.SizedBox(height: 10),

                // Tabulka relací v daném týdnu
                pw.TableHelper.fromTextArray(
                  headerStyle: pw.TextStyle(
                    fontSize: 9.5,
                    fontWeight: pw.FontWeight.bold,
                    color: _textMuted,
                  ),
                  cellStyle: pw.TextStyle(fontSize: 9.5, color: _textMain),
                  headerDecoration: pw.BoxDecoration(
                    color: PdfColor.fromHex('#f8fafc'),
                  ),
                  border: pw.TableBorder(
                    horizontalInside: pw.BorderSide(color: _borderLight),
                    top: pw.BorderSide(color: _borderLight),
                    bottom: pw.BorderSide(color: _borderLight),
                  ),
                  cellPadding: const pw.EdgeInsets.symmetric(
                      horizontal: 8, vertical: 5),
                  headers: const [
                    'Datum',
                    'Splněné cviky',
                    'Čas cvičení',
                    'Plnění plánu',
                    'Hodnocení',
                  ],
                  data: week.rows.map((r) {
                    return [
                      r.dateCz,
                      '${r.validCount} / ${r.totalCount} cviků',
                      _formatTime(r.watchSeconds),
                      '${r.adherence.toStringAsFixed(1)} %',
                      r.statusLabel,
                    ];
                  }).toList(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Vektorový čárový graf (bez popisků nad body)
  static pw.Widget _buildLineChart({
    required List<double?> values,
    required List<String> xLabels,
    required double height,
  }) {
    return pw.SizedBox(
      height: height,
      width: double.infinity,
      child: pw.CustomPaint(
        painter: (canvas, size) {
          const double leftMargin = 34.0;
          const double rightMargin = 12.0;
          const double topMargin = 10.0;
          const double bottomMargin = 20.0;

          final double chartW = size.x - leftMargin - rightMargin;
          final double chartH = size.y - topMargin - bottomMargin;
          if (chartW <= 0 || chartH <= 0 || values.isEmpty) return;

          // Vodorovná mřížka 0 %, 25 %, 50 %, 75 %, 100 %
          for (int i = 0; i <= 4; i++) {
            final pct = i * 25;
            final y = bottomMargin + (chartH * (pct / 100.0));

            canvas
              ..setStrokeColor(
                  i == 0 ? PdfColors.grey500 : PdfColors.grey300)
              ..setLineWidth(i == 0 ? 1.0 : 0.6)
              ..moveTo(leftMargin, y)
              ..lineTo(leftMargin + chartW, y)
              ..strokePath();
          }

          // Svislá osa Y
          canvas
            ..setStrokeColor(PdfColors.grey500)
            ..setLineWidth(1.0)
            ..moveTo(leftMargin, bottomMargin)
            ..lineTo(leftMargin, bottomMargin + chartH)
            ..strokePath();

          final int count = values.length;
          final double stepX = count > 1 ? chartW / (count - 1) : chartW / 2;

          // Zjištění platných souřadnic bodů
          final List<PdfPoint> points = [];
          for (int i = 0; i < count; i++) {
            final v = values[i];
            if (v == null) continue;
            final clamped = v.clamp(0.0, 100.0);
            final x = count > 1 ? leftMargin + stepX * i : leftMargin + stepX;
            final y = bottomMargin + (chartH * (clamped / 100.0));
            points.add(PdfPoint(x, y));
          }

          // Vykreslení spojovací čáry
          if (points.length > 1) {
            canvas
              ..setStrokeColor(_primary)
              ..setLineWidth(2.2)
              ..moveTo(points.first.x, points.first.y);
            for (int i = 1; i < points.length; i++) {
              canvas.lineTo(points[i].x, points[i].y);
            }
            canvas.strokePath();
          }

          // Vykreslení bodů
          for (final pt in points) {
            canvas
              ..setFillColor(_primary)
              ..drawEllipse(pt.x, pt.y, 3.2, 3.2)
              ..fillPath();
          }
        },
        child: pw.Stack(
          children: [
            // Popisky osy Y (0 % až 100 %)
            for (int i = 0; i <= 4; i++)
              pw.Positioned(
                left: 0,
                top: 4 + ((height - 30) * (1 - i / 4.0)),
                child: pw.Text(
                  '${i * 25}%',
                  style: pw.TextStyle(fontSize: 7.5, color: _textMuted),
                ),
              ),
            // Popisky osy X pod grafem
            pw.Positioned(
              left: 34,
              right: 12,
              bottom: 2,
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: _thinLabels(xLabels).map((lbl) {
                  return pw.Text(
                    lbl,
                    style: pw.TextStyle(fontSize: 8, color: _textMain),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Pokud je v celkovém grafu hodně dnů, prořídí popisky osy X, aby se nepřekrývaly
  static List<String> _thinLabels(List<String> labels) {
    if (labels.length <= 10) return labels;
    final step = (labels.length / 8).ceil();
    return List.generate(labels.length, (i) {
      if (i == 0 || i == labels.length - 1 || i % step == 0) {
        return labels[i];
      }
      return '';
    });
  }

  static pw.Widget _metaRow(String label, String value) {
    return pw.RichText(
      text: pw.TextSpan(
        style: pw.TextStyle(fontSize: 9, color: _textMain),
        children: [
          pw.TextSpan(
            text: label,
            style: pw.TextStyle(
                fontWeight: pw.FontWeight.bold, color: _textMuted),
          ),
          pw.TextSpan(text: value),
        ],
      ),
    );
  }

  static pw.Widget _badge(String text) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        border: pw.Border.all(color: _primaryBorder),
        borderRadius: pw.BorderRadius.circular(10),
      ),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: 8.5,
          fontWeight: pw.FontWeight.bold,
          color: _primary,
        ),
      ),
    );
  }

  static String _formatTime(int seconds) {
    final min = seconds ~/ 60;
    final sec = seconds % 60;
    return '${min}m ${sec}s';
  }

  static String _formatDateCz(String isoDate) {
    final parsed = DateTime.tryParse(isoDate);
    if (parsed == null) return isoDate;
    return '${parsed.day}. ${parsed.month}. ${parsed.year}';
  }

  /// Seskupí dny a relace do týdnů (Po–Ne)
  static List<_WeekReportData> _groupIntoWeeks(
  List<String> sortedDates,
  Map<String, double> bestAdherenceByDate,
  Map<String, List> sessionsByDate,
  ) {
  if (sortedDates.isEmpty) return [];

  final Map<DateTime, List<String>> datesByMonday = {};
  for (final dStr in sortedDates) {
  final dt = DateTime.tryParse(dStr);
  if (dt == null) continue;
  final midnight = DateTime(dt.year, dt.month, dt.day);
  final monday = midnight.subtract(Duration(days: midnight.weekday - 1));
  datesByMonday.putIfAbsent(monday, () => []).add(dStr);
  }

  final mondays = datesByMonday.keys.toList()..sort();
  final List<_WeekReportData> result = [];

  for (final monday in mondays) {
  final sunday = monday.add(const Duration(days: 6));
  final label =
  '${monday.day}. ${monday.month}. – ${sunday.day}. ${sunday.month}. ${sunday.year}';

  final List<double?> dailyValues = [];
  double sumBest = 0.0;
  int activeDays = 0;
  int totalSec = 0;
  final List<_SessionRowData> rows = [];

  for (int i = 0; i < 7; i++) {
  final day = monday.add(Duration(days: i));
  final key =
  '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

  final bestVal = bestAdherenceByDate[key];
  dailyValues.add(bestVal ?? 0.0);

  if (bestVal != null) {
  sumBest += bestVal;
  if (bestVal > 0) activeDays++;
  }

  final daySessions = sessionsByDate[key] ?? [];
  for (final s in daySessions) {
  final watchSec =
  (s['totalActualWatchtimeSec'] as num?)?.toInt() ?? 0;
  final adh =
  (s['overallAdherencePercent'] as num?)?.toDouble() ?? 0.0;
  final valid = s['validExercisesCount'] as int? ?? 0;
  final total = s['totalPrescribedExercises'] as int? ?? 0;
  totalSec += watchSec;

  String status = 'Necvičeno';
  if (adh >= 80) {
  status = 'Splněno';
  } else if (adh > 0) {
  status = 'Částečně';
  }

  rows.add(_SessionRowData(
  dateCz: _formatDateCz(key),
  validCount: valid,
  totalCount: total,
  watchSeconds: watchSec,
  adherence: adh,
  statusLabel: status,
  ));
  }
  }

  result.add(_WeekReportData(
  weekLabel: label,
  avgAdherence: activeDays > 0 ? (sumBest / activeDays) : 0.0,
  activeDays: activeDays,
  totalSeconds: totalSec,
  dailyValues: dailyValues,
  rows: rows,
  ));
  }

  return result;
  }
}

class _WeekReportData {
  final String weekLabel;
  final double avgAdherence;
  final int activeDays;
  final int totalSeconds;
  final List<double?> dailyValues;
  final List<_SessionRowData> rows;

  _WeekReportData({
    required this.weekLabel,
    required this.avgAdherence,
    required this.activeDays,
    required this.totalSeconds,
    required this.dailyValues,
    required this.rows,
  });
}

class _SessionRowData {
  final String dateCz;
  final int validCount;
  final int totalCount;
  final int watchSeconds;
  final double adherence;
  final String statusLabel;

  _SessionRowData({
    required this.dateCz,
    required this.validCount,
    required this.totalCount,
    required this.watchSeconds,
    required this.adherence,
    required this.statusLabel,
  });
}