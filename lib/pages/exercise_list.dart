import 'package:flutter/material.dart';
import 'package:a_dysfagie/data/exercise_data.dart';

class ExerciseList extends StatefulWidget {
  const ExerciseList({super.key});

  @override
  State<ExerciseList> createState() => _ExerciseListState();
}

class _ExerciseListState extends State<ExerciseList> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.teal[100],
      appBar: AppBar(
        backgroundColor: Colors.teal[700],
        title: Text('Seznam cviků', style: TextStyle(color: Colors.white, fontSize: 28),
        ),
        centerTitle: true,
      ),
      body: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 5,vertical: 5),
        itemCount: allExercises.length,
        itemBuilder: (context,index){
          final exercise = allExercises[index];

          return Card(
            margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            child: CheckboxListTile(
                activeColor: Colors.teal[700],
                title: Text(exercise.name,style: TextStyle(fontSize: 20,color: Colors.teal[900])),
                value: exercise.isSelected,
                onChanged: (bool? newValue) {
                  setState(() {
                    exercise.isSelected = newValue ?? false;
                  });
                  saveChosenExercises();
                },
            ),
          );
        },
      ),
    );
  }
}
