
class Exercise {
  final String name;
  final String category;
  final List<String> steps;
  final String? equipment;
  final String? videoPath;
  bool isSelected;


  Exercise({
    required this.name,
    required this.category,
    required this.steps,
    this.equipment,
    this.videoPath,
    this.isSelected = false,
  });
}