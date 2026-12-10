import 'package:flutter/material.dart';
import 'package:a_dysfagie/models/exercise.dart';
import 'package:a_dysfagie/data/exercise_data.dart';
import 'package:a_dysfagie/pages/exercise_go.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class Home extends StatefulWidget {
  final bool isDemoMode;

  const Home({
    super.key,
    this.isDemoMode = false, // Výchozí hodnota je false (běžný pacient)
  });

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  /// Velký informační blok uprostřed obrazovky, pokud lékař ještě nevybral cviky
  Future<void> _showNoExercisesDialog(BuildContext context) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext dialogContext) {
        return Dialog(
          backgroundColor: const Color(0xFFE0F2F1), // Stejné jemné pozadí jako v exercise_go
          insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: Colors.teal.shade700, width: 2.5),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Zavírací křížek v pravém horním rohu
                Align(
                  alignment: Alignment.topRight,
                  child: IconButton(
                    icon: Icon(
                      Icons.close,
                      color: Colors.teal[900],
                      size: 30,
                    ),
                    tooltip: 'Zavřít',
                    onPressed: () {
                      Navigator.of(dialogContext).pop();
                    },
                  ),
                ),

                // Informační ikona
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.amber[700],
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withAlpha(35),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.assignment_late_outlined,
                    size: 54,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 18),

                Text(
                  'Zatím nemáte vybrané cviky',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: Colors.teal[900],
                  ),
                ),
                const SizedBox(height: 12),

                const Text(
                  'Váš ošetřující lékař nebo logoped vám zatím nenastavil individuální cvičební plán. '
                      'Mezitím si můžete přečíst informace o dysfagii a zásadách bezpečného polykání.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 22,
                    height: 1.4,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 24),

                // Hlavní tlačítko pro přechod na edukační stránku
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.of(dialogContext).pop(); // Nejprve zavře dialog
                      Navigator.pushNamed(context, '/information');
                    },
                    icon: const Icon(Icons.menu_book_rounded, size: 26),
                    label: const Text(
                      'Přečíst si informace',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.teal[700],
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Vedlejší tlačítko pro zavření okna
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.of(dialogContext).pop();
                    },
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.teal[900],
                      side: BorderSide(color: Colors.teal.shade700, width: 2),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Zavřít',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.teal[100],
      appBar: AppBar(
        backgroundColor: Colors.teal[700],
        title: Text(
          widget.isDemoMode ? 'Aplikace Dysfagie(Ukázkový režim)' : 'Aplikace Dysfagie',
          style: const TextStyle(color: Colors.white, fontSize: 30),
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          // Jemná lišta pro ukázkový režim zachovávající teal paletu
          if (widget.isDemoMode)
            Container(
              color: Colors.teal[900],
              width: double.infinity,
              padding: const EdgeInsets.all(8.0),
              child: const Text(
                'Předváděcí režim pro pacienta – zpřístupněny všechny cviky',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          Expanded(
            child: Center(
              child: InkWell(
                onTap: () async {
                  List<Exercise> exercisesToPractice = [];
                  Map<String, int> exerciseRepetitions = {};

                  if (widget.isDemoMode) {
                    // V Ukázkovém/Demo režimu lékaře jsou přístupné všechny cviky
                    exercisesToPractice = allExercises;
                    exerciseRepetitions = {
                      for (final exercise in allExercises) exercise.name: 10,
                    };
                  } else {
                    // 1. Zjistíme ID přihlášeného pacienta
                    final user = FirebaseAuth.instance.currentUser;
                    if (user != null) {
                      // 2. Načteme uložené cviky z kolekce assigned_exercises
                      final docSnap = await FirebaseFirestore.instance
                          .collection('assigned_exercises')
                          .doc(user.uid)
                          .get();

                      if (docSnap.exists) {
                        final data = docSnap.data() ?? {};
                        List<dynamic> assignedNames = data['exercises'] ?? [];
                        final rawReps = Map<String, dynamic>.from(data['repetitions'] ?? {});

                        // 3. Vybereme pouze ty cviky z aplikace, které má pacient přiřazené od lékaře
                        exercisesToPractice = allExercises
                            .where((exercise) => assignedNames.contains(exercise.name))
                            .toList();

                        // 4. Načteme počet opakování pro jednotlivé přiřazené cviky
                        for (final exercise in exercisesToPractice) {
                          final value = rawReps[exercise.name];
                          if (value is int) {
                            exerciseRepetitions[exercise.name] = value;
                          }
                        }
                      }
                    }
                  }

                  if (!mounted) return;

                  if (exercisesToPractice.isEmpty) {
                    await _showNoExercisesDialog(context);
                  } else {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => ExerciseGo(
                          chosenExercises: exercisesToPractice,
                          exerciseRepetitions: exerciseRepetitions,
                        ),
                      ),
                    );
                  }
                },
                customBorder: const CircleBorder(),
                child: Container(
                  width: 200,
                  height: 200,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.teal[700]!,
                      width: 5,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(1),
                    child: Image.asset(
                      'assets/swallowicon.png',
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Container(
            color: Colors.teal[700],
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      onPressed: () {
                        Navigator.pushNamed(context, '/information');
                      },
                      icon: const Icon(
                        Icons.lightbulb_outline_rounded,
                      ),
                      iconSize: 70,
                      color: Colors.white,
                      style: IconButton.styleFrom(
                        shape: const CircleBorder(
                          side: BorderSide(color: Colors.white, width: 3),
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        Navigator.pushNamed(context, '/statistics');
                      },
                      icon: const Icon(
                        Icons.bar_chart,
                      ),
                      iconSize: 70,
                      color: Colors.white,
                      style: IconButton.styleFrom(
                        shape: const CircleBorder(
                          side: BorderSide(color: Colors.white, width: 3),
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () {},
                      icon: const Icon(
                        Icons.email_outlined,
                      ),
                      iconSize: 70,
                      color: Colors.white,
                      style: IconButton.styleFrom(
                        shape: const CircleBorder(
                          side: BorderSide(color: Colors.white, width: 3),
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        Navigator.pushNamed(context, '/settings');
                      },
                      icon: const Icon(
                        Icons.settings,
                      ),
                      iconSize: 70,
                      color: Colors.white,
                      style: IconButton.styleFrom(
                        shape: const CircleBorder(
                          side: BorderSide(color: Colors.white, width: 3),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}