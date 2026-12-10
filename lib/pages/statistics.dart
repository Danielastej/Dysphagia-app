import 'package:flutter/material.dart';
import 'package:a_dysfagie/data/stats_service.dart';

class StatisticsPage extends StatefulWidget {
  const StatisticsPage({super.key});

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
  bool isLoading = true; // Na začátku načítáme = true

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final today = await StatsService.getTodaySeconds();
      final week = await StatsService.getWeeklyStats();
      final adherence = await StatsService.getAdherence();

      if (mounted) {
        setState(() {
          todaySeconds = today;
          weekSeconds = week['celkemSekund'] ?? 0;
          activeDays = week['aktivniDni'] ?? 0;
          dailyAdherence = (adherence['denniAdherence'] as num?)?.toDouble() ?? 0.0;
          weeklyAdherence = (adherence['tydenniAdherence'] as num?)?.toDouble() ?? 0.0;
          weekLabel = adherence['tydenPopisek'] as String? ?? '';
        });
      }
    } catch (e) {
      debugPrint('Chyba na stránce statistiky: $e');
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false; // Načítání dokončeno = false
        });
      }
    }
  }

  String _formatTime(int seconds) {
    final min = seconds ~/ 60;
    final sec = seconds % 60;
    return '${min}m ${sec}s';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.teal[100],
      appBar: AppBar(
        backgroundColor: Colors.teal[700],
        title: const Text('Statistiky cvičení', style: TextStyle(color: Colors.white, fontSize: 30)),
        centerTitle: true,
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Card(
              child: ListTile(
                leading: Icon(Icons.today, color: Colors.teal[700], size: 36),
                title: const Text('Dnešní čas cvičení', style: TextStyle(fontSize: 18)),
                subtitle: Text(
                  _formatTime(todaySeconds),
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Card(
              child: ListTile(
                leading: Icon(Icons.calendar_view_week, color: Colors.teal[700], size: 36),
                title: const Text('Aktivita za posledních 7 dní', style: TextStyle(fontSize: 18)),
                subtitle: Text(
                  '$activeDays z 7 dní cvičeno',
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Card(
              child: ListTile(
                leading: Icon(Icons.timer, color: Colors.teal[700], size: 36),
                title: const Text('Celkový čas za týden', style: TextStyle(fontSize: 18)),
                subtitle: Text(
                  _formatTime(weekSeconds),
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Card(
              elevation: 3,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: ListTile(
                leading: Icon(Icons.check_circle_outline, color: Colors.teal[700], size: 36),
                title: const Text('Denní adherence', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                subtitle: const Text('Plnění dnešního cvičebního plánu', style: TextStyle(fontSize: 15)),
                trailing: Text(
                  '${dailyAdherence.toStringAsFixed(1)} %',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.teal[800]),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              elevation: 3,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: ListTile(
                leading: Icon(Icons.trending_up, color: Colors.teal[700], size: 36),
                title: const Text('Týdenní adherence', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                subtitle: Text(
                  'Období $weekLabel (Po–Ne)',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
                trailing: Text(
                  '${weeklyAdherence.toStringAsFixed(1)} %',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.teal[800]),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}