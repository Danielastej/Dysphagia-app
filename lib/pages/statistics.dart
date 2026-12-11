import 'package:flutter/material.dart';
import 'package:a_dysfagie/data/stats_service.dart';
import 'package:a_dysfagie/data/pdf_report_service.dart';
import 'package:printing/printing.dart';
import 'package:a_dysfagie/data/pdf_report_service.dart';
import 'package:printing/printing.dart';

class StatisticsPage extends StatefulWidget {
  final String? patientId;
  final String? patientName;

  const StatisticsPage({
    super.key,
    this.patientId,
    this.patientName,
  });

  @override
  State<StatisticsPage> createState() => _StatisticsPageState();
}

class _StatisticsPageState extends State<StatisticsPage> {
  int todaySeconds = 0;
  int weekSeconds = 0;
  int activeDays = 0;
  double dailyAdherence = 0.0;
  double weeklyAdherence = 0.0;
  String weekLabel = '';
  List weeklyChartDays = [];
  List patientSessions = [];
  bool isLoading = true;

  bool get _isDoctorView => widget.patientId != null;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      if (_isDoctorView) {
        final stats =
        await StatsService.getPatientStatsFromFirestore(widget.patientId!);
        if (mounted) {
          setState(() {
            todaySeconds = stats['dnesSekund'] as int? ?? 0;
            weekSeconds = stats['tydenSekund'] as int? ?? 0;
            activeDays = stats['aktivniDni'] as int? ?? 0;
            dailyAdherence =
                (stats['denniAdherence'] as num?)?.toDouble() ?? 0.0;
            weeklyAdherence =
                (stats['tydenniAdherence'] as num?)?.toDouble() ?? 0.0;
            weekLabel = stats['tydenPopisek'] as String? ?? '';
            weeklyChartDays =
                List.from(stats['tydenniGraf'] ?? []);
            patientSessions =
                List.from(stats['relace'] ?? []);
          });
        }
      } else {
        await StatsService.syncPendingSessions();

        final today = await StatsService.getTodaySeconds();
        final week = await StatsService.getWeeklyStats();
        final adherence = await StatsService.getAdherence();

        if (mounted) {
          setState(() {
            todaySeconds = today;
            weekSeconds = week['celkemSekund'] ?? 0;
            activeDays = week['aktivniDni'] ?? 0;
            dailyAdherence =
                (adherence['denniAdherence'] as num?)?.toDouble() ?? 0.0;
            weeklyAdherence =
                (adherence['tydenniAdherence'] as num?)?.toDouble() ?? 0.0;
            weekLabel = adherence['tydenPopisek'] as String? ?? '';
          });
        }
      }
    } catch (e) {
      debugPrint('Chyba na stránce statistiky: $e');
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  String _formatTime(int seconds) {
    final min = seconds ~/ 60;
    final sec = seconds % 60;
    return '${min}m ${sec}s';
  }

  String _formatDateCz(String isoDate) {
    final parsed = DateTime.tryParse(isoDate);
    if (parsed == null) return isoDate;
    return '${parsed.day}. ${parsed.month}. ${parsed.year}';
  }

  String _translateStatus(String status) {
    switch (status) {
      case 'validCompleted':
        return 'Splněno';
      case 'partiallyCompleted':
        return 'Částečně';
      case 'skipped':
        return 'Přeskočeno';
      case 'idleDetected':
        return 'Neaktivita';
      default:
        return status;
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'validCompleted':
        return Colors.green.shade700;
      case 'partiallyCompleted':
        return Colors.orange.shade800;
      case 'skipped':
      case 'idleDetected':
        return Colors.red.shade700;
      default:
        return Colors.grey.shade700;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.teal[100],
      appBar: AppBar(
        backgroundColor: Colors.teal[700],
        foregroundColor: Colors.white,
        title: Text(
          _isDoctorView
              ? 'Statistiky: ${widget.patientName ?? 'Pacient'}'
              : 'Statistiky cvičení',
          style: TextStyle(
            color: Colors.white,
            fontSize: _isDoctorView ? 22 : 30,
          ),
        ),
        centerTitle: true,
        actions: [
          if (_isDoctorView && !isLoading)
            IconButton(
              icon: const Icon(Icons.picture_as_pdf),
              tooltip: 'Vygenerovat PDF zprávu',
              onPressed: () async {
                final pdfBytes = await PdfReportService.generateReportPdf(
                  patientId: widget.patientId!,
                  sessions: patientSessions,
                );
                await Printing.layoutPdf(
                  onLayout: (_) async => pdfBytes,
                  name: 'zprava_${widget.patientId}.pdf',
                );
              },
            ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: ListTile(
                leading:
                Icon(Icons.today, color: Colors.teal[700], size: 36),
                title: const Text('Dnešní čas cvičení',
                    style: TextStyle(fontSize: 18)),
                subtitle: Text(
                  _formatTime(todaySeconds),
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.bold),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Card(
              child: ListTile(
                leading: Icon(Icons.calendar_view_week,
                    color: Colors.teal[700], size: 36),
                title: const Text('Aktivita za posledních 7 dní',
                    style: TextStyle(fontSize: 18)),
                subtitle: Text(
                  '$activeDays z 7 dní cvičeno',
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.bold),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Card(
              child: ListTile(
                leading:
                Icon(Icons.timer, color: Colors.teal[700], size: 36),
                title: const Text('Celkový čas za týden',
                    style: TextStyle(fontSize: 18)),
                subtitle: Text(
                  _formatTime(weekSeconds),
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.bold),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Card(
              elevation: 3,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              child: ListTile(
                leading: Icon(Icons.check_circle_outline,
                    color: Colors.teal[700], size: 36),
                title: const Text('Denní adherence',
                    style: TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold)),
                subtitle: const Text('Plnění dnešního cvičebního plánu',
                    style: TextStyle(fontSize: 15)),
                trailing: Text(
                  '${dailyAdherence.toStringAsFixed(1)} %',
                  style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.teal[800]),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              elevation: 3,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              child: ListTile(
                leading: Icon(Icons.trending_up,
                    color: Colors.teal[700], size: 36),
                title: const Text('Týdenní adherence',
                    style: TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold)),
                subtitle: Text(
                  'Období $weekLabel (Po–Ne)',
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w600),
                ),
                trailing: Text(
                  '${weeklyAdherence.toStringAsFixed(1)} %',
                  style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.teal[800]),
                ),
              ),
            ),

            // Graf a historie relací v doktorském režimu
            if (_isDoctorView) ...[
              const SizedBox(height: 16),
              AdherenceLineChartCard(
                weekLabel: weekLabel,
                daysData: weeklyChartDays,
                series: [
                  AdherenceChartSeries(
                    label: 'Adherence',
                    color: Colors.teal.shade700,
                    values: weeklyChartDays
                        .map((d) => (d['adherence'] as num?)?.toDouble())
                        .toList(),
                  ),
                  // Do budoucna sem lze jednoduše přidat další čáru (AdherenceChartSeries)
                ],
              ),

              const SizedBox(height: 20),
              Text(
                'Historie cvičebních relací (${patientSessions.length})',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.teal[900],
                ),
              ),
              const SizedBox(height: 8),
              if (patientSessions.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16.0),
                    child: Text(
                      'Pacient zatím nedokončil žádné cvičení.',
                      style: TextStyle(fontSize: 16, color: Colors.grey),
                    ),
                  ),
                )
              else
                ...patientSessions.map((session) {
                  final dateStr =
                  _formatDateCz(session['date'] as String? ?? '');
                  final adherence =
                      (session['overallAdherencePercent'] as num?)
                          ?.toDouble() ??
                          0.0;
                  final validCount =
                      session['validExercisesCount'] as int? ?? 0;
                  final totalCount =
                      session['totalPrescribedExercises'] as int? ?? 0;
                  final watchSec =
                      session['totalActualWatchtimeSec'] as int? ?? 0;
                  final exercises = List.from(
                      session['exercises'] ?? []);

                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ExpansionTile(
                      title: Text(
                        '$dateStr  •  Adherence ${adherence.toStringAsFixed(1)} %',
                        style:
                        const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        'Splněno $validCount z $totalCount cviků  •  Čas: ${_formatTime(watchSec)}',
                      ),
                      children: exercises.map((ex) {
                        final name =
                            ex['exerciseName'] as String? ?? 'Cvik';
                        final status = ex['status'] as String? ?? '';
                        final screenTime =
                            ex['screenTimeSec'] as int? ?? 0;
                        final targetTime =
                            ex['targetDurationSec'] as int? ?? 0;
                        final videoPlayed =
                            ex['videoPlayed'] as bool? ?? false;

                        return ListTile(
                          dense: true,
                          title: Text(
                            name,
                            style: const TextStyle(
                                fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            'Čas: ${screenTime}s / ${targetTime}s  •  Video puštěno: ${videoPlayed ? 'Ano' : 'Ne'}',
                          ),
                          trailing: Text(
                            _translateStatus(status),
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: _statusColor(status),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  );
                }),
            ],
          ],
        ),
      ),
    );
  }
}

/// Datová řada pro čárový graf (připraveno pro zobrazení 1 i více čar)
class AdherenceChartSeries {
  final String label;
  final Color color;
  final List<double?> values; // 7 hodnot (Po–Ne), null = budoucí den

  const AdherenceChartSeries({
    required this.label,
    required this.color,
    required this.values,
  });
}

/// Karta s čárovým grafem adherence v průběhu týdne (Po–Ne)
class AdherenceLineChartCard extends StatelessWidget {
  final String weekLabel;
  final List daysData;
  final List<AdherenceChartSeries> series;

  const AdherenceLineChartCard({
    super.key,
    required this.weekLabel,
    required this.daysData,
    required this.series,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 16, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Aktivita v týdnu ($weekLabel)',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.teal[900],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Legenda (připravena i pro více čar)
            Wrap(
              spacing: 16,
              runSpacing: 6,
              children: series.map((s) {
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 14,
                      height: 4,
                      decoration: BoxDecoration(
                        color: s.color,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      s.label,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
            const SizedBox(height: 14),

            SizedBox(
              height: 220,
              width: double.infinity,
              child: CustomPaint(
                painter: _AdherenceChartPainter(
                  daysData: daysData,
                  series: series,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AdherenceChartPainter extends CustomPainter {
  final List daysData;
  final List<AdherenceChartSeries> series;

  _AdherenceChartPainter({
    required this.daysData,
    required this.series,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const double leftMargin = 42.0;
    const double rightMargin = 14.0;
    const double topMargin = 18.0;
    const double bottomMargin = 38.0;

    final double chartWidth = size.width - leftMargin - rightMargin;
    final double chartHeight = size.height - topMargin - bottomMargin;

    if (chartWidth <= 0 || chartHeight <= 0 || daysData.isEmpty) return;

    final gridPaint = Paint()
      ..color = Colors.grey.shade300
      ..strokeWidth = 1.0;

    final axisPaint = Paint()
      ..color = Colors.grey.shade500
      ..strokeWidth = 1.2;

    // 1. Vodorovné vodicí čáry a popisky osy Y (0 %, 25 %, 50 %, 75 %, 100 %)
    for (int i = 0; i <= 4; i++) {
      final percent = i * 25;
      final y = topMargin + chartHeight - (chartHeight * (percent / 100.0));

      canvas.drawLine(
        Offset(leftMargin, y),
        Offset(leftMargin + chartWidth, y),
        i == 0 ? axisPaint : gridPaint,
      );

      final textPainter = TextPainter(
        text: TextSpan(
          text: '$percent %',
          style: TextStyle(
            color: Colors.grey.shade700,
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      textPainter.paint(
        canvas,
        Offset(leftMargin - textPainter.width - 6, y - textPainter.height / 2),
      );
    }

    // Svislá osa Y
    canvas.drawLine(
      Offset(leftMargin, topMargin),
      Offset(leftMargin, topMargin + chartHeight),
      axisPaint,
    );

    final int count = daysData.length;
    final double stepX = count > 1 ? chartWidth / (count - 1) : 0;

    // 2. Popisky osy X (Po–Ne + datum)
    for (int i = 0; i < count; i++) {
      final x = leftMargin + (stepX * i);
      final dayShort = daysData[i]['dayShort'] as String? ?? '';
      final dateShort = daysData[i]['dateShort'] as String? ?? '';

      final dayPainter = TextPainter(
        text: TextSpan(
          text: '$dayShort\n$dateShort',
          style: TextStyle(
            color: Colors.grey.shade800,
            fontSize: 11,
            height: 1.2,
            fontWeight: FontWeight.w600,
          ),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout();

      dayPainter.paint(
        canvas,
        Offset(x - dayPainter.width / 2, topMargin + chartHeight + 6),
      );
    }

    // 3. Vykreslení jednotlivých datových čar a bodů
    for (final s in series) {
      final linePaint = Paint()
        ..color = s.color
        ..strokeWidth = 3.0
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;

      final pointFillPaint = Paint()
        ..color = s.color
        ..style = PaintingStyle.fill;

      final pointBorderPaint = Paint()
        ..color = Colors.white
        ..strokeWidth = 2.0
        ..style = PaintingStyle.stroke;

      final path = Path();
      bool hasStarted = false;
      final List<Offset> validPoints = [];
      final List<double> validValues = [];

      for (int i = 0; i < count && i < s.values.length; i++) {
        final val = s.values[i];
        if (val == null) continue;

        final clamped = val.clamp(0.0, 100.0);
        final x = leftMargin + (stepX * i);
        final y = topMargin + chartHeight - (chartHeight * (clamped / 100.0));
        final pt = Offset(x, y);

        validPoints.add(pt);
        validValues.add(clamped);

        if (!hasStarted) {
          path.moveTo(x, y);
          hasStarted = true;
        } else {
          path.lineTo(x, y);
        }
      }

      if (validPoints.length > 1) {
        canvas.drawPath(path, linePaint);
      }

      for (int i = 0; i < validPoints.length; i++) {
        final pt = validPoints[i];
        final val = validValues[i];

        canvas.drawCircle(pt, 5.0, pointFillPaint);
        canvas.drawCircle(pt, 5.0, pointBorderPaint);

        // Hodnota v % nad bodem (jen pokud je > 0 %, aby nebyl graf přeplácaný)
        if (val > 0) {
          final valPainter = TextPainter(
            text: TextSpan(
              text: '${val.round()}%',
              style: TextStyle(
                color: s.color,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();

          valPainter.paint(
            canvas,
            Offset(pt.dx - valPainter.width / 2, pt.dy - 17),
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _AdherenceChartPainter oldDelegate) {
    return oldDelegate.daysData != daysData || oldDelegate.series != series;
  }
}