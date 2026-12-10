import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:a_dysfagie/models/exercise.dart';
import 'package:a_dysfagie/data/exercise_data.dart';
import 'package:a_dysfagie/pages/home.dart';
import 'package:a_dysfagie/pages/statistics.dart';

class DoctorHome extends StatefulWidget {
  const DoctorHome({super.key});

  @override
  State<DoctorHome> createState() => _DoctorHomeState();
}

class _DoctorHomeState extends State<DoctorHome> {
  final User? currentUser = FirebaseAuth.instance.currentUser;

  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
  }

  void _showAddPatientDialog() {
    final emailController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Připojit pacienta'),
        content: TextField(
          controller: emailController,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(
            labelText: 'E-mail pacienta',
            hintText: 'pacient@email.cz',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Zrušit'),
          ),
          ElevatedButton(
            onPressed: () async {
              final email = emailController.text.trim();
              if (email.isEmpty) return;

              final query = await FirebaseFirestore.instance
                  .collection('users')
                  .where('email', isEqualTo: email)
                  .where('role', isEqualTo: 'patient')
                  .get();

              if (query.docs.isNotEmpty) {
                final patientDoc = query.docs.first;
                await FirebaseFirestore.instance
                    .collection('users')
                    .doc(patientDoc.id)
                    .update({'doctorId': currentUser?.uid});

                if (!mounted) return;
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Pacient $email byl úspěšně přidán.')),
                );
              } else {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Pacient s tímto e-mailem nebyl nalezen.'),
                  ),
                );
              }
            },
            child: const Text('Přidat'),
          ),
        ],
      ),
    );
  }

  void _configurePatientExercises(String patientId, String patientName) async {
    // Načteme stávající nastavené cviky a opakování pacienta z Firestore
    final docSnap = await FirebaseFirestore.instance
        .collection('assigned_exercises')
        .doc(patientId)
        .get();

    final validExerciseNames = allExercises.map((e) => e.name).toSet();

    List<String> currentAssigned = [];
    Map<String, int> currentRepetitions = {};

    if (docSnap.exists) {
      final data = docSnap.data() ?? {};
      final rawAssigned = List<String>.from(data['exercises'] ?? []);
      currentAssigned = rawAssigned
          .where((name) => validExerciseNames.contains(name))
          .toList();

      final rawReps = Map<String, dynamic>.from(data['repetitions'] ?? {});
      for (final name in currentAssigned) {
        final value = rawReps[name];
        currentRepetitions[name] = value is int ? value : 10;
      }
    }

    // Seskupíme cviky ze souboru exercise_data.dart podle kategorie
    final Map<String, List<Exercise>> exercisesByCategory = {};
    for (var exercise in allExercises) {
      exercisesByCategory.putIfAbsent(exercise.category, () => []).add(exercise);
    }
    final categoryList = exercisesByCategory.keys.toList();

    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            return SafeArea(
              top: false,
              child: SizedBox(
                height: MediaQuery.of(context).size.height * 0.85,
                child: Padding(
                  padding: EdgeInsets.only(
                    top: 20,
                    left: 20,
                    right: 20,
                    bottom: MediaQuery.of(context).viewInsets.bottom + 20,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Cviky pro: $patientName',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Vybráno cviků: ${currentAssigned.length}',
                        style: TextStyle(
                          color: Colors.teal[700],
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Posouvatelný seznam kategorií a cviků
                      Expanded(
                        child: ListView.builder(
                          itemCount: categoryList.length,
                          itemBuilder: (context, index) {
                            final category = categoryList[index];
                            final exercisesInCategory =
                            exercisesByCategory[category]!;

                            final selectedCount = exercisesInCategory
                                .where((c) => currentAssigned.contains(c.name))
                                .length;

                            return Card(
                              margin: const EdgeInsets.only(bottom: 8),
                              child: ExpansionTile(
                                initiallyExpanded: selectedCount > 0,
                                title: Text(
                                  category,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold),
                                ),
                                subtitle: selectedCount > 0
                                    ? Text(
                                  'Vybráno: $selectedCount z ${exercisesInCategory.length}',
                                  style:
                                  TextStyle(color: Colors.teal[700]),
                                )
                                    : null,
                                children: exercisesInCategory.map((exercise) {
                                  final isChecked =
                                  currentAssigned.contains(exercise.name);
                                  final reps =
                                      currentRepetitions[exercise.name] ?? 10;

                                  return Column(
                                    children: [
                                      CheckboxListTile(
                                        title: Text(exercise.name),
                                        subtitle: exercise.equipment != null
                                            ? Text(
                                          exercise.equipment!,
                                          style: const TextStyle(
                                              fontSize: 12),
                                        )
                                            : null,
                                        value: isChecked,
                                        activeColor: Colors.teal[700],
                                        onChanged: (bool? val) {
                                          setModalState(() {
                                            if (val == true) {
                                              currentAssigned
                                                  .add(exercise.name);
                                              currentRepetitions.putIfAbsent(
                                                  exercise.name, () => 10);
                                            } else {
                                              currentAssigned
                                                  .remove(exercise.name);
                                              currentRepetitions
                                                  .remove(exercise.name);
                                            }
                                          });
                                        },
                                      ),

                                      // Nastavení počtu opakování u zaškrtnutého cviku
                                      if (isChecked)
                                        Padding(
                                          padding: const EdgeInsets.fromLTRB(
                                              16, 0, 16, 12),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.teal[50],
                                              borderRadius:
                                              BorderRadius.circular(10),
                                              border: Border.all(
                                                color: Colors.teal.shade200,
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisAlignment:
                                              MainAxisAlignment
                                                  .spaceBetween,
                                              children: [
                                                Text(
                                                  'Počet opakování:',
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.w600,
                                                    color: Colors.teal[900],
                                                  ),
                                                ),
                                                Row(
                                                  children: [
                                                    IconButton(
                                                      onPressed: reps > 1
                                                          ? () {
                                                        setModalState(() {
                                                          currentRepetitions[
                                                          exercise
                                                              .name] =
                                                              reps - 1;
                                                        });
                                                      }
                                                          : null,
                                                      icon: const Icon(Icons
                                                          .remove_circle_outline),
                                                      color: Colors.teal[700],
                                                      constraints:
                                                      const BoxConstraints(),
                                                      padding:
                                                      const EdgeInsets.all(
                                                          4),
                                                    ),
                                                    SizedBox(
                                                      width: 44,
                                                      child: Text(
                                                        '$reps×',
                                                        textAlign:
                                                        TextAlign.center,
                                                        style: TextStyle(
                                                          fontSize: 16,
                                                          fontWeight:
                                                          FontWeight.bold,
                                                          color:
                                                          Colors.teal[900],
                                                        ),
                                                      ),
                                                    ),
                                                    IconButton(
                                                      onPressed: reps < 50
                                                          ? () {
                                                        setModalState(() {
                                                          currentRepetitions[
                                                          exercise
                                                              .name] =
                                                              reps + 1;
                                                        });
                                                      }
                                                          : null,
                                                      icon: const Icon(Icons
                                                          .add_circle_outline),
                                                      color: Colors.teal[700],
                                                      constraints:
                                                      const BoxConstraints(),
                                                      padding:
                                                      const EdgeInsets.all(
                                                          4),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                    ],
                                  );
                                }).toList(),
                              ),
                            );
                          },
                        ),
                      ),

                      const SizedBox(height: 12),

                      // Spodní tlačítko pro uložení do Firestore
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.teal[700],
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () async {
                            await FirebaseFirestore.instance
                                .collection('assigned_exercises')
                                .doc(patientId)
                                .set({
                              'patientId': patientId,
                              'doctorId': currentUser?.uid,
                              'exercises': currentAssigned,
                              'repetitions': currentRepetitions,
                              'updatedAt': FieldValue.serverTimestamp(),
                            });

                            if (!mounted) return;
                            Navigator.pop(ctx);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content:
                                Text('Plán cvičení byl úspěšně uložen.'),
                              ),
                            );
                          },
                          child: const Text('ULOŽIT PLÁN CVIČENÍ'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.teal[700],
        foregroundColor: Colors.white,
        title: const Text('Lékařský panel'),
        actions: [
          TextButton.icon(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const Home(isDemoMode: true),
                ),
              );
            },
            icon: const Icon(Icons.play_circle_fill, color: Colors.white),
            label: const Text(
              'Do aplikace',
              style: TextStyle(color: Colors.white),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: _logout,
            tooltip: 'Odhlásit se',
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .where('role', isEqualTo: 'patient')
            .where('doctorId', isEqualTo: currentUser?.uid)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24.0),
                child: Text(
                  'Zatím nemáte přiřazené žádné pacienty.\nPřidejte pacienta pomocí tlačítka "+".',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, color: Colors.grey),
                ),
              ),
            );
          }

          final patients = snapshot.data!.docs;

          return ListView.builder(
            itemCount: patients.length,
            itemBuilder: (context, index) {
              final patient = patients[index].data() as Map<String, dynamic>;
              final patientId = patients[index].id;
              final name = patient['name'] ?? 'Bez jména';
              final email = patient['email'] ?? '';

              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.person),
                  ),
                  title: Text(
                    name,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(email),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: Icon(
                          Icons.bar_chart_rounded,
                          size: 28,
                          color: Colors.teal[700],
                        ),
                        tooltip: 'Statistiky pacienta',
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => StatisticsPage(
                                patientId: patientId,
                                patientName: name,
                              ),
                            ),
                          );
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.edit_note, size: 28),
                        tooltip: 'Nastavit cviky',
                        onPressed: () =>
                            _configurePatientExercises(patientId, name),
                      ),
                    ],
                  ),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => StatisticsPage(
                          patientId: patientId,
                          patientName: name,
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddPatientDialog,
        icon: const Icon(Icons.person_add),
        label: const Text('Přidat pacienta'),
      ),
    );
  }
}