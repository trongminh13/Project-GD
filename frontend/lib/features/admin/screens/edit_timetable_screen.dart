import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/core/services/academic_service.dart';
import 'package:ashadeep/core/services/timetable_service.dart';
import 'package:ashadeep/core/widgets/responsive_web_frame.dart';
import 'package:ashadeep/utils/constants.dart';
import 'package:ashadeep/core/models/school_class.dart';
import 'package:ashadeep/core/services/school_class_service.dart';

class EditTimetableScreen extends StatefulWidget {
  final TimetableService? timetableService;
  final AcademicService? academicService;

  const EditTimetableScreen({
    super.key,
    this.timetableService,
    this.academicService,
  });

  @override
  State<EditTimetableScreen> createState() => _EditTimetableScreenState();
}

class _EditTimetableScreenState extends State<EditTimetableScreen> {
  final _classService = ClassService();
  late final TimetableService _timetableService;
  late final AcademicService _academicService;

  List<SchoolClass> _classes = [];
  List<String> _availableSubjects = [];
  SchoolClass? _selectedClass;
  String _selectedDay = 'Monday';
  bool _isLoading = true;
  bool _isSaving = false;

  final List<String> _days = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
  ];

  // Timetable Data: List of Subjects for 8 periods
  List<String> _currentTimetable = List.generate(8, (index) => 'Free Period');

  @override
  void initState() {
    super.initState();
    _timetableService = widget.timetableService ?? TimetableService();
    _academicService = widget.academicService ?? AcademicService();
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    setState(() => _isLoading = true);
    var classes = _classService.getAllClasses();
    if (classes.isEmpty) {
      try {
        final remoteClasses = await _academicService.getClassesOptions();
        classes = remoteClasses.map((c) {
          final rawName = (c['name'] ?? c['className'] ?? 'Lớp ${c['id']}').toString();
          return SchoolClass(
            id: '${c['id']}',
            grade: rawName,
            section: '',
            subjects: const ['Toán học', 'Ngữ văn', 'Tiếng Anh'],
          );
        }).toList();
      } catch (_) {}
    }

    try {
      final subjects = await _academicService.getSubjects();
      _availableSubjects = subjects
          .map((s) => s['name']?.toString() ?? '')
          .where((n) => n.isNotEmpty)
          .toList();
    } catch (_) {}

    if (!mounted) return;
    setState(() {
      _classes = classes;
      if (_classes.isNotEmpty) {
        _selectedClass = _classes.first;
      }
      _isLoading = false;
    });
    await _loadTimetable();
  }

  Future<void> _loadTimetable() async {
    if (_selectedClass == null) return;
    final nextPeriods = List.generate(8, (_) => 'Free Period');
    try {
      final slots = await _timetableService.getClassTimetable(_selectedClass!.id);
      final dayKey = _selectedDay.toUpperCase();
      for (final slot in slots) {
        if (slot['dayOfWeek']?.toString().toUpperCase() == dayKey) {
          final p = slot['periodNumber'];
          final periodIdx = (p is int ? p : int.tryParse('$p') ?? 0) - 1;
          if (periodIdx >= 0 && periodIdx < 8) {
            nextPeriods[periodIdx] =
                slot['subjectName']?.toString() ?? 'Free Period';
          }
        }
      }
    } catch (_) {
      final savedTimetable = _selectedClass!.timetable[_selectedDay];
      if (savedTimetable != null && savedTimetable.length == 8) {
        for (int i = 0; i < 8; i++) {
          nextPeriods[i] = savedTimetable[i];
        }
      }
    }
    if (!mounted) return;
    setState(() => _currentTimetable = nextPeriods);
  }

  Future<void> _saveTimetable() async {
    if (_selectedClass == null || _isSaving) return;
    setState(() => _isSaving = true);
    try {
      final slotsPayload = <Map<String, dynamic>>[];
      for (int i = 0; i < _currentTimetable.length; i++) {
        final subj = _currentTimetable[i];
        if (subj != 'Free Period' && subj != 'Tiết trống') {
          slotsPayload.add({'periodNumber': i + 1, 'subjectName': subj});
        }
      }
      await _timetableService.saveClassDayTimetable(
        classId: _selectedClass!.id,
        dayOfWeek: _selectedDay,
        slots: slotsPayload,
      );
      _classService.updateTimetable(
        _selectedClass!.id,
        _selectedDay,
        _currentTimetable,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã lưu thời khóa biểu!')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Lỗi lưu thời khóa biểu: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showSubjectPicker(int periodIndex) {
    if (_selectedClass == null) return;

    final subjectSet = <String>{
      ..._availableSubjects,
      ..._selectedClass!.subjects,
    };
    final options = ['Tiết trống', ...subjectSet];

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Chọn môn học cho Tiết ${periodIndex + 1}'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: options.length,
            itemBuilder: (context, index) {
              final subject = options[index];
              return ListTile(
                title: Text(subject),
                onTap: () {
                  setState(() {
                    _currentTimetable[periodIndex] = subject;
                  });
                  Navigator.pop(context);
                },
              );
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveWebFrame.wrap(context, _buildScreenContent(context));
  }

  Widget _buildScreenContent(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundOf(context),
      appBar: AppBar(title: const Text('Quản lý thời khóa biểu'), elevation: 0),
      body: Column(
        children: [
          // Filters Section
          Container(
            padding: const EdgeInsets.all(16),
            color: Theme.of(context).colorScheme.surface,
            child: Column(
              children: [
                DropdownButtonFormField<SchoolClass>(
                  initialValue: _selectedClass,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Chọn lớp học',
                    border: OutlineInputBorder(),
                  ),
                  items: _classes
                      .map(
                        (c) => DropdownMenuItem(
                          value: c,
                          child: Text('Thời khóa biểu lớp ${c.grade}'),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    setState(() {
                      _selectedClass = val;
                      _loadTimetable();
                    });
                  },
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 50,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _days.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final day = _days[index];
                      final isSelected = day == _selectedDay;
                      return ChoiceChip(
                        label: Text(day),
                        selected: isSelected,
                        onSelected: (selected) {
                          if (selected) {
                            setState(() {
                              _selectedDay = day;
                              _loadTimetable();
                            });
                          }
                        },
                        selectedColor: AppColors.primaryOf(context),
                        labelStyle: TextStyle(
                          color: isSelected
                              ? Colors.white
                              : AppColors.textPrimaryOf(context),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Periods List
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: 8,
              itemBuilder: (context, index) {
                final subject = _currentTimetable[index];
                return Card(
                  elevation: 0,
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: AppColors.secondaryOf(
                        context,
                      ).withValues(alpha: 0.1),
                      child: Text(
                        '${index + 1}',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppColors.secondaryOf(context),
                        ),
                      ),
                    ),
                    title: Text(
                      'Tiết ${index + 1}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      subject == 'Free Period' ? 'Tiết trống' : subject,
                      style: TextStyle(
                        color:
                            (subject == 'Free Period' ||
                                subject == 'Tiết trống')
                            ? AppColors.textTertiaryOf(context)
                            : AppColors.primaryOf(context),
                        fontSize: 16,
                      ),
                    ),
                    trailing: Icon(
                      Icons.edit,
                      color: AppColors.textTertiaryOf(context),
                    ),
                    onTap: () => _showSubjectPicker(index),
                  ),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey('btn_save_timetable'),
        onPressed: _isLoading || _isSaving ? null : _saveTimetable,
        backgroundColor: AppColors.primaryOf(context),
        icon: const Icon(Icons.save, color: Colors.white),
        label: Text(
          _isSaving ? 'Đang lưu...' : 'Lưu thời khóa biểu',
          style: const TextStyle(color: Colors.white),
        ),
      ),
    );
  }
}
