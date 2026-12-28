import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/features/student/widgets/student_segmented_tab_bar.dart';

/// Bộ chọn Học kỳ (Học kỳ I, Học kỳ II, Cả năm)
class MarksSemesterSelector extends StatelessWidget {
  final int selectedSemester;
  final ValueChanged<int> onSelectSemester;

  const MarksSemesterSelector({
    super.key,
    required this.selectedSemester,
    required this.onSelectSemester,
  });

  @override
  Widget build(BuildContext context) {
    return StudentSegmentedTabBar(
      tabs: const [
        StudentSegmentedTab(value: '1', label: 'Học kỳ I'),
        StudentSegmentedTab(value: '2', label: 'Học kỳ II'),
        StudentSegmentedTab(value: '3', label: 'Cả năm'),
      ],
      selectedValue: selectedSemester.toString(),
      onChanged: (value) => onSelectSemester(int.parse(value)),
    );
  }
}
