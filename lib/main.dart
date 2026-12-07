import 'package:a_dysfagie/data/exercise_data.dart';
import 'package:cloud_firestore/cloud_firestore.dart' hide Settings;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'firebase_options.dart';
import 'package:a_dysfagie/pages/doctor_home.dart';
import 'package:a_dysfagie/pages/exercise_list.dart';
import 'package:a_dysfagie/pages/home.dart';
import 'package:a_dysfagie/pages/information.dart';
import 'package:a_dysfagie/pages/loading.dart';
import 'package:a_dysfagie/pages/login.dart';
import 'package:a_dysfagie/pages/settings.dart';
import 'package:a_dysfagie/pages/statistics.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  await loadChosenExercises();

  String initialRoute = '/login';
  final User? currentUser = FirebaseAuth.instance.currentUser;

  if (currentUser != null) {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser.uid)
          .get();

      if (doc.exists) {
        final role = doc.data()?['role'];
        if (role == 'doctor' || role == 'lekar') {
          initialRoute = '/doctor_home';
        } else {
          initialRoute = '/home';
        }
      }
    } catch (e) {
      initialRoute = '/login';
    }
  }

  runApp(MaterialApp(
    initialRoute: initialRoute,
      routes: {
        '/login': (context) => const Login(),
        '/loading': (context) => Loading(),
        '/home': (context) => Home(),
        '/doctor_home': (context) => DoctorHome(),
        '/settings': (context) => Settings(),
        '/exercise_list': (context) => ExerciseList(),
        '/information': (context) => Information(),
        '/statistics': (context) => StatisticsPage(),
      },
  ));
}



