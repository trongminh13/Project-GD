import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/core/services/school_class_service.dart';
import 'package:ashadeep/core/services/teacher_portal_service.dart';
import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:ashadeep/core/widgets/adaptive_portal_modal.dart';
import 'package:ashadeep/core/widgets/app_empty_card.dart';
import 'package:ashadeep/core/widgets/responsive_web_frame.dart';
import 'package:ashadeep/features/teacher/screens/student_attendance_screen.dart';
import 'package:ashadeep/features/teacher/screens/upload_marks_screen.dart';
import 'package:ashadeep/features/teacher/widgets/teacher_identity_card.dart';
import 'package:ashadeep/core/models/school_class.dart';

/// Dữ liệu biểu diễn một tiết học trong thời khóa biểu
class TimetableSlot {
  final String day; // 'Thứ 2', 'Thứ 3', ...
  final int period; // 1 -> 5
  final String timeRange;
  final TimeOfDay startTime;
  final TimeOfDay endTime;
  final String subject;
  final String topic;
  final String classId;
  final String className;
  final String room;
  final Color accentColor;
  final bool isClassSpecific;
  final bool isGradableSubject;

  const TimetableSlot({
    required this.day,
    required this.period,
    required this.timeRange,
    required this.startTime,
    required this.endTime,
    required this.subject,
    required this.topic,
    this.classId = '',
    required this.className,
    required this.room,
    this.accentColor = const Color(0xFF2563EB),
    this.isClassSpecific = true,
    this.isGradableSubject = true,
  });
}

/// Màn hình Thời khóa biểu & Lịch giảng dạy của Giáo viên
/// Hỗ trợ cả 2 chế độ:
/// 1. "Theo ngày": Xem danh sách tiết dạy chi tiết, trạng thái tiết học (Đang dạy / Sắp tới / Đã hoàn thành)
/// 2. "Lưới cả tuần": Lưới ma trận thời khóa biểu responsive (Thứ 2 - Thứ 7 x Tiết 1 - Tiết 5)
class TimetableScreen extends StatefulWidget {
  final String teacherId;
  final String teacherName;
  final List<SchoolClass> teachingClasses;

  const TimetableScreen({
    super.key,
    this.teacherId = '',
    this.teacherName = 'Lê Thu Hà',
    this.teachingClasses = const [],
  });

  @override
  State<TimetableScreen> createState() => _TimetableScreenState();
}

class _TimetableScreenState extends State<TimetableScreen> {
  static const List<String> _days = [
    'Thứ 2',
    'Thứ 3',
    'Thứ 4',
    'Thứ 5',
    'Thứ 6',
    'Thứ 7',
  ];

  static const List<String> _periodTimes = [
    '07:45 - 08:30',
    '08:45 - 09:30',
    '09:45 - 10:30',
    '10:45 - 11:30',
    '13:30 - 14:15',
  ];

  static const List<TimeOfDay> _periodStarts = [
    TimeOfDay(hour: 7, minute: 45),
    TimeOfDay(hour: 8, minute: 45),
    TimeOfDay(hour: 9, minute: 45),
    TimeOfDay(hour: 10, minute: 45),
    TimeOfDay(hour: 13, minute: 30),
  ];

  static const List<TimeOfDay> _periodEnds = [
    TimeOfDay(hour: 8, minute: 30),
    TimeOfDay(hour: 9, minute: 30),
    TimeOfDay(hour: 10, minute: 30),
    TimeOfDay(hour: 11, minute: 30),
    TimeOfDay(hour: 14, minute: 15),
  ];

  final _portalService = TeacherPortalService();

  String _selectedDay = 'Thứ 2';
  int _viewMode = 0; // 0: Theo ngày, 1: Theo tuần
  bool _isLoading = false;

  List<SchoolClass> _classes = [];
  List<TimetableSlot> _schedule = [];

  @override
  void initState() {
    super.initState();
    _classes = List<SchoolClass>.from(widget.teachingClasses);
    _selectTodayDefault();
    _loadSchedule();
  }

  void _selectTodayDefault() {
    final weekday = DateTime.now().weekday; // 1 = Mon, ..., 7 = Sun
    if (weekday >= 1 && weekday <= 6) {
      _selectedDay = _days[weekday - 1];
    } else {
      _selectedDay = _days[0]; // Chủ nhật -> Mặc định Thứ 2
    }
  }

  String _normalizeDayName(String raw) {
    final lower = raw.trim().toLowerCase();
    if (lower.startsWith('mon') || lower == 'thứ 2' || lower == 't2') {
      return 'Thứ 2';
    }
    if (lower.startsWith('tue') || lower == 'thứ 3' || lower == 't3') {
      return 'Thứ 3';
    }
    if (lower.startsWith('wed') || lower == 'thứ 4' || lower == 't4') {
      return 'Thứ 4';
    }
    if (lower.startsWith('thu') || lower == 'thứ 5' || lower == 't5') {
      return 'Thứ 5';
    }
    if (lower.startsWith('fri') || lower == 'thứ 6' || lower == 't6') {
      return 'Thứ 6';
    }
    if (lower.startsWith('sat') || lower == 'thứ 7' || lower == 't7') {
      return 'Thứ 7';
    }
    return raw;
  }

  Color _subjectColor(String subject) {
    final lower = subject.toLowerCase();
    if (lower.contains('toán')) return const Color(0xFF2563EB);
    if (lower.contains('tiếng việt') || lower.contains('ngữ văn')) {
      return const Color(0xFF059669);
    }
    if (lower.contains('tiếng anh')) return const Color(0xFF0284C7);
    if (lower.contains('đạo đức')) return const Color(0xFFD97706);
    if (lower.contains('tự nhiên') || lower.contains('khoa học')) {
      return const Color(0xFF7C3AED);
    }
    if (lower.contains('chào cờ')) return const Color(0xFFE11D48);
    if (lower.contains('tin học')) return const Color(0xFF0D9488);
    if (lower.contains('mỹ thuật')) return const Color(0xFFDB2777);
    if (lower.contains('âm nhạc')) return const Color(0xFF9333EA);
    if (lower.contains('sinh hoạt lớp')) return const Color(0xFF16A34A);
    return const Color(0xFF4F46E5);
  }

  bool _isGradableSubjectName(String subject) {
    final lower = subject.toLowerCase();
    return !lower.contains('chào cờ') &&
        !lower.contains('sinh hoạt') &&
        !lower.contains('hđtn') &&
        !lower.contains('hoạt động trải nghiệm');
  }

  Future<void> _loadSchedule() async {
    // 1. Kiểm tra lịch dạy từ ClassService cache thật nếu có
    final classServiceSchedule = ClassService().getTeacherSchedule(
      widget.teacherName,
    );
    if (classServiceSchedule.isNotEmpty) {
      final mapped = classServiceSchedule.map((raw) {
        final period = ((raw['period'] as num?)?.toInt() ?? 1).clamp(1, 5);
        final subj = raw['subject']?.toString() ?? 'Môn học';
        final cls = raw['class']?.toString() ?? '';
        return TimetableSlot(
          day: _normalizeDayName(raw['day']?.toString() ?? 'Thứ 2'),
          period: period,
          timeRange: _periodTimes[period - 1],
          startTime: _periodStarts[period - 1],
          endTime: _periodEnds[period - 1],
          subject: subj,
          topic: 'Tiết giảng dạy chính khóa',
          classId: _resolveClassId(cls),
          className: cls,
          room: raw['room']?.toString() ?? 'Phòng học',
          accentColor: _subjectColor(subj),
          isClassSpecific: cls.isNotEmpty,
          isGradableSubject: _isGradableSubjectName(subj),
        );
      }).toList();
      if (mounted) {
        setState(() => _schedule = mapped);
      }
      return;
    }

    // 2. Ở Demo Mode, ưu tiên lịch giảng dạy mẫu đầy đủ 22 tiết thay vì timetable rút gọn của demoClass3A
    if (_portalService.isDemoActive) {
      if (mounted) {
        setState(() {
          _schedule = _buildDemoSchedule();
        });
      }
      return;
    }

    // 3. Nếu có teachingClasses với timetable thật truyền vào
    final fromPassedClasses = _buildFromTeachingClasses(_classes);
    if (fromPassedClasses.isNotEmpty) {
      if (mounted) {
        setState(() => _schedule = fromPassedClasses);
      }
      return;
    }

    // 4. Không ở Demo Mode và chưa có timetable: gọi TeacherPortalService lấy phân công thật
    setState(() => _isLoading = true);
    final ctx = await _portalService.fetchTeacherContext(
      teacherId: widget.teacherId,
      teacherName: widget.teacherName,
    );
    if (!mounted) return;
    _classes = ctx.teachingClasses;
    final realSchedule = _buildFromTeachingClasses(_classes);
    setState(() {
      _schedule = realSchedule;
      _isLoading = false;
    });
  }

  List<TimetableSlot> _buildFromTeachingClasses(List<SchoolClass> classes) {
    final List<TimetableSlot> slots = [];
    for (final sc in classes) {
      sc.timetable.forEach((dayKey, subjects) {
        final normalizedDay = _normalizeDayName(dayKey);
        if (!_days.contains(normalizedDay)) return;
        for (int i = 0; i < subjects.length && i < 5; i++) {
          final subj = subjects[i];
          final assigned = sc.subjectTeachers[subj];
          if (assigned != null &&
              assigned.isNotEmpty &&
              assigned != widget.teacherName) {
            continue;
          }
          slots.add(
            TimetableSlot(
              day: normalizedDay,
              period: i + 1,
              timeRange: _periodTimes[i],
              startTime: _periodStarts[i],
              endTime: _periodEnds[i],
              subject: subj,
              topic: 'Chương trình giảng dạy theo phân công',
              classId: sc.id,
              className: sc.name,
              room: 'Phòng ${sc.name}',
              accentColor: _subjectColor(subj),
              isClassSpecific: true,
              isGradableSubject: _isGradableSubjectName(subj),
            ),
          );
        }
      });
    }
    return slots;
  }

  String _resolveClassId(String className) {
    for (final sc in _classes) {
      if (sc.name == className ||
          '${sc.grade}${sc.section}' == className.replaceAll('-', '')) {
        return sc.id;
      }
    }
    if (className.contains('3-B') || className.contains('3B')) return '302';
    if (className.contains('3-A') || className.contains('3A')) return '301';
    return '301';
  }

  List<TimetableSlot> _buildDemoSchedule() {
    return [
      // Thứ 2
      const TimetableSlot(
        day: 'Thứ 2',
        period: 1,
        timeRange: '07:45 - 08:30',
        startTime: TimeOfDay(hour: 7, minute: 45),
        endTime: TimeOfDay(hour: 8, minute: 30),
        subject: 'Chào cờ & SHDC',
        topic: 'Sinh hoạt dưới cờ toàn trường - Tuần mới năng động',
        classId: '301',
        className: '3-A',
        room: 'Sân trường',
        accentColor: Color(0xFFE11D48),
        isGradableSubject: false,
      ),
      const TimetableSlot(
        day: 'Thứ 2',
        period: 2,
        timeRange: '08:45 - 09:30',
        startTime: TimeOfDay(hour: 8, minute: 45),
        endTime: TimeOfDay(hour: 9, minute: 30),
        subject: 'Toán',
        topic: 'Bài 15: Phép nhân số có 3 chữ số với số có 1 chữ số',
        classId: '301',
        className: '3-A',
        room: 'Phòng 204',
        accentColor: Color(0xFF2563EB),
      ),
      const TimetableSlot(
        day: 'Thứ 2',
        period: 3,
        timeRange: '09:45 - 10:30',
        startTime: TimeOfDay(hour: 9, minute: 45),
        endTime: TimeOfDay(hour: 10, minute: 30),
        subject: 'Tiếng Việt',
        topic: 'Luyện từ và câu: Mở rộng vốn từ Trường học',
        classId: '301',
        className: '3-A',
        room: 'Phòng 204',
        accentColor: Color(0xFF059669),
      ),
      const TimetableSlot(
        day: 'Thứ 2',
        period: 4,
        timeRange: '10:45 - 11:30',
        startTime: TimeOfDay(hour: 10, minute: 45),
        endTime: TimeOfDay(hour: 11, minute: 30),
        subject: 'Đạo đức',
        topic: 'Bài 4: Giữ lời hứa với bạn bè và thầy cô',
        classId: '301',
        className: '3-A',
        room: 'Phòng 204',
        accentColor: Color(0xFFD97706),
      ),

      // Thứ 3
      const TimetableSlot(
        day: 'Thứ 3',
        period: 1,
        timeRange: '07:45 - 08:30',
        startTime: TimeOfDay(hour: 7, minute: 45),
        endTime: TimeOfDay(hour: 8, minute: 30),
        subject: 'Tiếng Việt',
        topic: 'Tập đọc: Người mẹ (Truyện Andersen)',
        classId: '301',
        className: '3-A',
        room: 'Phòng 204',
        accentColor: Color(0xFF059669),
      ),
      const TimetableSlot(
        day: 'Thứ 3',
        period: 2,
        timeRange: '08:45 - 09:30',
        startTime: TimeOfDay(hour: 8, minute: 45),
        endTime: TimeOfDay(hour: 9, minute: 30),
        subject: 'Toán',
        topic: 'Luyện tập chung: Phép tính nhân chia cơ bản',
        classId: '301',
        className: '3-A',
        room: 'Phòng 204',
        accentColor: Color(0xFF2563EB),
      ),
      const TimetableSlot(
        day: 'Thứ 3',
        period: 3,
        timeRange: '09:45 - 10:30',
        startTime: TimeOfDay(hour: 9, minute: 45),
        endTime: TimeOfDay(hour: 10, minute: 30),
        subject: 'Tự nhiên & Xã hội',
        topic: 'Chủ đề: Họ hàng nội ngoại và các mối quan hệ ruột thịt',
        classId: '301',
        className: '3-A',
        room: 'Phòng 204',
        accentColor: Color(0xFF7C3AED),
      ),
      const TimetableSlot(
        day: 'Thứ 3',
        period: 4,
        timeRange: '10:45 - 11:30',
        startTime: TimeOfDay(hour: 10, minute: 45),
        endTime: TimeOfDay(hour: 11, minute: 30),
        subject: 'Toán',
        topic: 'Bài 16: Phép chia hết và phép chia có dư',
        classId: '302',
        className: '3-B',
        room: 'Phòng 205',
        accentColor: Color(0xFF2563EB),
      ),

      // Thứ 4
      const TimetableSlot(
        day: 'Thứ 4',
        period: 1,
        timeRange: '07:45 - 08:30',
        startTime: TimeOfDay(hour: 7, minute: 45),
        endTime: TimeOfDay(hour: 8, minute: 30),
        subject: 'Toán',
        topic: 'Bảng chia 7 và ứng dụng thực tiễn',
        classId: '301',
        className: '3-A',
        room: 'Phòng 204',
        accentColor: Color(0xFF2563EB),
      ),
      const TimetableSlot(
        day: 'Thứ 4',
        period: 2,
        timeRange: '08:45 - 09:30',
        startTime: TimeOfDay(hour: 8, minute: 45),
        endTime: TimeOfDay(hour: 9, minute: 30),
        subject: 'Mỹ thuật',
        topic: 'Chủ đề: Sắc màu quê hương em',
        classId: '301',
        className: '3-A',
        room: 'Phòng Mỹ thuật',
        accentColor: Color(0xFFDB2777),
      ),
      const TimetableSlot(
        day: 'Thứ 4',
        period: 3,
        timeRange: '09:45 - 10:30',
        startTime: TimeOfDay(hour: 9, minute: 45),
        endTime: TimeOfDay(hour: 10, minute: 30),
        subject: 'Tiếng Anh',
        topic: 'Unit 4: My Classroom - Vocabulary & Listening',
        classId: '301',
        className: '3-A',
        room: 'Phòng Ngoại ngữ',
        accentColor: Color(0xFF0284C7),
      ),
      const TimetableSlot(
        day: 'Thứ 4',
        period: 4,
        timeRange: '10:45 - 11:30',
        startTime: TimeOfDay(hour: 10, minute: 45),
        endTime: TimeOfDay(hour: 11, minute: 30),
        subject: 'Tin học',
        topic: 'Làm quen với bàn phím máy tính và luyện gõ 10 ngón',
        classId: '301',
        className: '3-A',
        room: 'Phòng Tin học 1',
        accentColor: Color(0xFF0D9488),
      ),

      // Thứ 5
      const TimetableSlot(
        day: 'Thứ 5',
        period: 1,
        timeRange: '07:45 - 08:30',
        startTime: TimeOfDay(hour: 7, minute: 45),
        endTime: TimeOfDay(hour: 8, minute: 30),
        subject: 'Tiếng Việt',
        topic: 'Chính tả (Nghe - viết): Chiếc áo len',
        classId: '301',
        className: '3-A',
        room: 'Phòng 204',
        accentColor: Color(0xFF059669),
      ),
      const TimetableSlot(
        day: 'Thứ 5',
        period: 2,
        timeRange: '08:45 - 09:30',
        startTime: TimeOfDay(hour: 8, minute: 45),
        endTime: TimeOfDay(hour: 9, minute: 30),
        subject: 'Toán',
        topic: 'Giảm đi một số lần - Bài tập thực hành',
        classId: '301',
        className: '3-A',
        room: 'Phòng 204',
        accentColor: Color(0xFF2563EB),
      ),
      const TimetableSlot(
        day: 'Thứ 5',
        period: 3,
        timeRange: '09:45 - 10:30',
        startTime: TimeOfDay(hour: 9, minute: 45),
        endTime: TimeOfDay(hour: 10, minute: 30),
        subject: 'HĐTN',
        topic: 'Hoạt động trải nghiệm: Tình bạn tuổi thơ',
        classId: '301',
        className: '3-A',
        room: 'Phòng 204',
        accentColor: Color(0xFFEA580C),
        isGradableSubject: false,
      ),
      const TimetableSlot(
        day: 'Thứ 5',
        period: 4,
        timeRange: '10:45 - 11:30',
        startTime: TimeOfDay(hour: 10, minute: 45),
        endTime: TimeOfDay(hour: 11, minute: 30),
        subject: 'Tiếng Việt',
        topic: 'Luyện đọc mở rộng sách báo thiếu nhi',
        classId: '302',
        className: '3-B',
        room: 'Phòng 205',
        accentColor: Color(0xFF059669),
      ),

      // Thứ 6
      const TimetableSlot(
        day: 'Thứ 6',
        period: 1,
        timeRange: '07:45 - 08:30',
        startTime: TimeOfDay(hour: 7, minute: 45),
        endTime: TimeOfDay(hour: 8, minute: 30),
        subject: 'Toán',
        topic: 'Kiểm tra đánh giá thường xuyên TX1 (Học kỳ I)',
        classId: '301',
        className: '3-A',
        room: 'Phòng 204',
        accentColor: Color(0xFF2563EB),
      ),
      const TimetableSlot(
        day: 'Thứ 6',
        period: 2,
        timeRange: '08:45 - 09:30',
        startTime: TimeOfDay(hour: 8, minute: 45),
        endTime: TimeOfDay(hour: 9, minute: 30),
        subject: 'Tiếng Việt',
        topic: 'Tập làm văn: Kể về một người lao động em yêu quý',
        classId: '301',
        className: '3-A',
        room: 'Phòng 204',
        accentColor: Color(0xFF059669),
      ),
      const TimetableSlot(
        day: 'Thứ 6',
        period: 3,
        timeRange: '09:45 - 10:30',
        startTime: TimeOfDay(hour: 9, minute: 45),
        endTime: TimeOfDay(hour: 10, minute: 30),
        subject: 'Âm nhạc',
        topic: 'Học hát: Em yêu trường em (Nhạc & lời: Hoàng Vân)',
        classId: '301',
        className: '3-A',
        room: 'Phòng Âm nhạc',
        accentColor: Color(0xFF9333EA),
      ),
      const TimetableSlot(
        day: 'Thứ 6',
        period: 4,
        timeRange: '10:45 - 11:30',
        startTime: TimeOfDay(hour: 10, minute: 45),
        endTime: TimeOfDay(hour: 11, minute: 30),
        subject: 'Sinh hoạt lớp',
        topic:
            'Tổng kết thi đua tuần, biểu dương nề nếp và phương hướng tuần tới',
        classId: '301',
        className: '3-A',
        room: 'Phòng 204',
        accentColor: Color(0xFF16A34A),
        isGradableSubject: false,
      ),

      // Thứ 7
      const TimetableSlot(
        day: 'Thứ 7',
        period: 1,
        timeRange: '07:45 - 08:30',
        startTime: TimeOfDay(hour: 7, minute: 45),
        endTime: TimeOfDay(hour: 8, minute: 30),
        subject: 'Toán',
        topic: 'Bồi dưỡng học sinh năng khiếu Toán khối 3',
        classId: '301',
        className: '3-A',
        room: 'Phòng 204',
        accentColor: Color(0xFF2563EB),
      ),
      const TimetableSlot(
        day: 'Thứ 7',
        period: 2,
        timeRange: '08:45 - 09:30',
        startTime: TimeOfDay(hour: 8, minute: 45),
        endTime: TimeOfDay(hour: 9, minute: 30),
        subject: 'Sinh hoạt chuyên môn',
        topic: 'Họp tổ chuyên môn Khối 3: Đổi mới phương pháp dạy học',
        className: 'Khối 3',
        room: 'Hội trường B',
        accentColor: Color(0xFF4F46E5),
        isClassSpecific: false,
        isGradableSubject: false,
      ),
    ];
  }

  bool _isToday(String day) {
    final weekday = DateTime.now().weekday;
    if (weekday < 1 || weekday > 6) return false;
    return _days[weekday - 1] == day;
  }

  bool _isTimeBetween(TimeOfDay now, TimeOfDay start, TimeOfDay end) {
    final nowM = now.hour * 60 + now.minute;
    final startM = start.hour * 60 + start.minute;
    final endM = end.hour * 60 + end.minute;
    return nowM >= startM && nowM < endM;
  }

  bool _isPast(TimeOfDay now, TimeOfDay end) {
    final nowM = now.hour * 60 + now.minute;
    final endM = end.hour * 60 + end.minute;
    return nowM >= endM;
  }

  void _openAttendance(TimetableSlot slot) {
    final resolvedId = slot.classId.isNotEmpty
        ? slot.classId
        : _resolveClassId(slot.className);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StudentAttendanceScreen(
          classId: resolvedId,
          classKey: slot.className,
          className: 'Lớp ${slot.className}',
        ),
      ),
    );
  }

  void _openGradebook(TimetableSlot slot) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => UploadMarksScreen(
          teacherId: widget.teacherId.isNotEmpty
              ? widget.teacherId
              : 'GV-DEMO-01',
          teacherName: widget.teacherName,
          initialClass: slot.className,
          initialSubject: slot.subject,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cardBg = TeacherUiStyle.cardBg(context);
    final textMain = TeacherUiStyle.textMain(context);
    final textSub = TeacherUiStyle.textSub(context);

    final scaffold = Scaffold(
      backgroundColor: TeacherUiStyle.surfaceAlt(context),
      appBar: AppBar(
        backgroundColor: cardBg,
        foregroundColor: textMain,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Lịch giảng dạy',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 18,
                color: textMain,
              ),
            ),
            Text(
              'Giáo viên: ${widget.teacherName}',
              style: TextStyle(
                fontSize: 12,
                color: textSub,
                fontWeight: FontWeight.normal,
              ),
            ),
          ],
        ),
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Chọn hôm nay',
            icon: const Icon(Icons.today_rounded),
            onPressed: () {
              setState(() {
                _selectTodayDefault();
              });
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _schedule.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: AppEmptyCard(
                  icon: Icons.calendar_month_outlined,
                  title: 'Chưa có thời khóa biểu',
                  message:
                      'Chưa có lịch phân công giảng dạy cho học kỳ hiện tại.',
                ),
              ),
            )
          : Column(
              children: [
                _buildHeaderControl(context),
                Expanded(
                  child: _viewMode == 0
                      ? _buildDailyView(context)
                      : _buildWeeklyGridView(context),
                ),
              ],
            ),
    );

    return TeacherUiStyle.wrapWebFrame(context, scaffold);
  }

  Widget _buildHeaderControl(BuildContext context) {
    final isDark = TeacherUiStyle.isDark(context);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      decoration: BoxDecoration(
        color: TeacherUiStyle.cardBg(context),
        border: Border(
          bottom: BorderSide(
            color: TeacherUiStyle.cardBorder(context),
            width: 1.0,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(
                      value: 0,
                      label: Text('Theo ngày'),
                      icon: Icon(Icons.view_day_outlined, size: 18),
                    ),
                    ButtonSegment(
                      value: 1,
                      label: Text('Lưới cả tuần'),
                      icon: Icon(Icons.grid_view_rounded, size: 18),
                    ),
                  ],
                  selected: {_viewMode},
                  onSelectionChanged: (set) {
                    setState(() => _viewMode = set.first);
                  },
                  style: ButtonStyle(
                    visualDensity: VisualDensity.compact,
                    shape: WidgetStatePropertyAll(
                      RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (_viewMode == 0) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 48,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _days.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final day = _days[index];
                  final isSelected = day == _selectedDay;
                  final isTodayDay = _isToday(day);

                  return InkWell(
                    onTap: () => setState(() => _selectedDay = day),
                    borderRadius: BorderRadius.circular(12),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppColors.primary
                            : (isTodayDay
                                  ? AppColors.primary.withValues(alpha: 0.12)
                                  : (isDark
                                        ? Colors.white10
                                        : AppColors.surfaceAlt)),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected
                              ? AppColors.primary
                              : (isTodayDay
                                    ? AppColors.primary
                                    : TeacherUiStyle.cardBorder(context)),
                          width: isTodayDay ? 1.5 : 1.0,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            day,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: isSelected
                                  ? Colors.white
                                  : (isTodayDay
                                        ? AppColors.primary
                                        : TeacherUiStyle.textMain(context)),
                            ),
                          ),
                          if (isTodayDay)
                            Container(
                              margin: const EdgeInsets.only(top: 2),
                              width: 4,
                              height: 4,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isSelected
                                    ? Colors.white
                                    : AppColors.primary,
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// 1. Giao diện xem theo ngày
  Widget _buildDailyView(BuildContext context) {
    final daySlots = _schedule.where((s) => s.day == _selectedDay).toList()
      ..sort((a, b) => a.period.compareTo(b.period));

    if (daySlots.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.event_busy_rounded,
              size: 56,
              color: TeacherUiStyle.textSub(context),
            ),
            const SizedBox(height: 12),
            Text(
              'Không có tiết dạy vào $_selectedDay',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: TeacherUiStyle.textSub(context),
              ),
            ),
          ],
        ),
      );
    }

    final isTodayDay = _isToday(_selectedDay);
    final currentTime = TimeOfDay.now();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          margin: const EdgeInsets.only(bottom: 14),
          decoration: BoxDecoration(
            color: TeacherUiStyle.cardBg(context),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: TeacherUiStyle.cardBorder(context)),
          ),
          child: Row(
            children: [
              Icon(
                Icons.calendar_today_rounded,
                size: 18,
                color: AppColors.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '$_selectedDay • ${daySlots.length} tiết giảng dạy ${isTodayDay ? "• Hôm nay" : ""}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: TeacherUiStyle.textMain(context),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Học kỳ I',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
        ),
        ...daySlots.map((slot) {
          final isNow =
              isTodayDay &&
              _isTimeBetween(currentTime, slot.startTime, slot.endTime);
          final isPast = isTodayDay && _isPast(currentTime, slot.endTime);

          return _buildPeriodCard(
            context,
            slot: slot,
            isNow: isNow,
            isPast: isPast,
            isToday: isTodayDay,
          );
        }),
      ],
    );
  }

  Widget _buildPeriodCard(
    BuildContext context, {
    required TimetableSlot slot,
    required bool isNow,
    required bool isPast,
    required bool isToday,
  }) {
    final isDark = TeacherUiStyle.isDark(context);

    Widget statusBadge;
    if (isNow) {
      statusBadge = Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: const Color(0xFF16A34A),
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.radio_button_checked, size: 10, color: Colors.white),
            SizedBox(width: 4),
            Text(
              'ĐANG DẠY',
              style: TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      );
    } else if (isToday && !isPast) {
      statusBadge = Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          'SẮP TỚI',
          style: TextStyle(
            color: AppColors.primary,
            fontSize: 10,
            fontWeight: FontWeight.bold,
          ),
        ),
      );
    } else if (isPast ||
        (!isToday && _days.indexOf(slot.day) < DateTime.now().weekday - 1)) {
      statusBadge = Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: Colors.grey.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          'ĐÃ HOÀN THÀNH',
          style: TextStyle(
            color: isDark ? Colors.white60 : Colors.black54,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
    } else {
      statusBadge = const SizedBox.shrink();
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isNow
            ? AppColors.primary.withValues(alpha: 0.05)
            : TeacherUiStyle.cardBg(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isNow ? AppColors.primary : TeacherUiStyle.cardBorder(context),
          width: isNow ? 2.0 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isNow ? 0.08 : 0.03),
            blurRadius: isNow ? 10 : 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: slot.accentColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'Tiết ${slot.period}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: slot.accentColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      slot.timeRange,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: TeacherUiStyle.textSub(context),
                      ),
                    ),
                  ],
                ),
                statusBadge,
              ],
            ),
          ),
          const Divider(height: 1, thickness: 0.5),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  slot.subject,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: TeacherUiStyle.textMain(context),
                  ),
                ),
                if (slot.topic.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    slot.topic,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.35,
                      color: TeacherUiStyle.textSub(context),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (slot.className.isNotEmpty)
                      _buildInfoChip(
                        context,
                        icon: Icons.school_outlined,
                        label: slot.isClassSpecific
                            ? 'Lớp ${slot.className}'
                            : slot.className,
                        color: AppColors.primary,
                      ),
                    _buildInfoChip(
                      context,
                      icon: Icons.meeting_room_outlined,
                      label: slot.room,
                      color: Colors.teal,
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (slot.isClassSpecific)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.02)
                    : AppColors.surfaceAlt,
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(13),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      foregroundColor: AppColors.primary,
                    ),
                    icon: const Icon(Icons.fact_check_outlined, size: 16),
                    label: const Text(
                      'Điểm danh',
                      style: TextStyle(fontSize: 12),
                    ),
                    onPressed: () => _openAttendance(slot),
                  ),
                  if (slot.isGradableSubject) ...[
                    const SizedBox(width: 4),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        foregroundColor: AppColors.primary,
                      ),
                      icon: const Icon(Icons.grade_outlined, size: 16),
                      label: const Text(
                        'Sổ điểm',
                        style: TextStyle(fontSize: 12),
                      ),
                      onPressed: () => _openGradebook(slot),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildInfoChip(
    BuildContext context, {
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  /// 2. Giao diện lưới thời khóa biểu ma trận cả tuần (Weekly Grid View)
  Widget _buildWeeklyGridView(BuildContext context) {
    const double colTimeWidth = 84.0;
    const double colDayWidth = 150.0;
    const double rowHeight = 92.0;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Container(
        decoration: BoxDecoration(
          color: TeacherUiStyle.cardBg(context),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: TeacherUiStyle.cardBorder(context)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Row: Tiết / Thứ 2 -> Thứ 7
              Container(
                height: 52,
                color: TeacherUiStyle.surfaceAlt(context),
                child: Row(
                  children: [
                    Container(
                      width: colTimeWidth,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        border: Border(
                          right: BorderSide(
                            color: TeacherUiStyle.cardBorder(context),
                          ),
                          bottom: BorderSide(
                            color: TeacherUiStyle.cardBorder(context),
                          ),
                        ),
                      ),
                      child: Text(
                        'Tiết / Giờ',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: TeacherUiStyle.textSub(context),
                        ),
                      ),
                    ),
                    ..._days.map((day) {
                      final isTodayDay = _isToday(day);
                      return Container(
                        width: colDayWidth,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: isTodayDay
                              ? AppColors.primary.withValues(alpha: 0.12)
                              : null,
                          border: Border(
                            right: BorderSide(
                              color: TeacherUiStyle.cardBorder(context),
                            ),
                            bottom: BorderSide(
                              color: TeacherUiStyle.cardBorder(context),
                            ),
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              day,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: isTodayDay
                                    ? AppColors.primary
                                    : TeacherUiStyle.textMain(context),
                              ),
                            ),
                            if (isTodayDay) ...[
                              const SizedBox(height: 2),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                  vertical: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primary,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Text(
                                  'Hôm nay',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),

              // Rows: 5 tiết học
              ...List.generate(5, (pIndex) {
                final period = pIndex + 1;
                final periodTime = _periodTimes[pIndex];

                return SizedBox(
                  height: rowHeight,
                  child: Row(
                    children: [
                      Container(
                        width: colTimeWidth,
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          color: TeacherUiStyle.surfaceAlt(context),
                          border: Border(
                            right: BorderSide(
                              color: TeacherUiStyle.cardBorder(context),
                            ),
                            bottom: BorderSide(
                              color: TeacherUiStyle.cardBorder(context),
                            ),
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'Tiết $period',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: TeacherUiStyle.textMain(context),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              periodTime,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 10,
                                color: TeacherUiStyle.textSub(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                      ..._days.map((day) {
                        final slot = _schedule
                            .cast<TimetableSlot?>()
                            .firstWhere(
                              (s) =>
                                  s != null &&
                                  s.day == day &&
                                  s.period == period,
                              orElse: () => null,
                            );

                        return Container(
                          width: colDayWidth,
                          height: rowHeight,
                          decoration: BoxDecoration(
                            border: Border(
                              right: BorderSide(
                                color: TeacherUiStyle.cardBorder(context),
                              ),
                              bottom: BorderSide(
                                color: TeacherUiStyle.cardBorder(context),
                              ),
                            ),
                          ),
                          padding: const EdgeInsets.all(4),
                          child: slot == null
                              ? Center(
                                  child: Text(
                                    '-',
                                    style: TextStyle(
                                      color: TeacherUiStyle.textSub(context),
                                    ),
                                  ),
                                )
                              : _buildGridSlotCell(context, slot),
                        );
                      }),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGridSlotCell(BuildContext context, TimetableSlot slot) {
    final isTodayDay = _isToday(slot.day);
    final isNow =
        isTodayDay &&
        _isTimeBetween(TimeOfDay.now(), slot.startTime, slot.endTime);

    return InkWell(
      onTap: () => _showSlotDetailsModal(context, slot),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
        decoration: BoxDecoration(
          color: slot.accentColor.withValues(alpha: isNow ? 0.20 : 0.08),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isNow
                ? AppColors.primary
                : slot.accentColor.withValues(alpha: 0.35),
            width: isNow ? 1.5 : 1.0,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    slot.subject,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: slot.accentColor,
                    ),
                  ),
                ),
                if (isNow)
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color(0xFF16A34A),
                    ),
                  ),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    slot.className,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: TeacherUiStyle.textMain(context),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    slot.room,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 9,
                      color: TeacherUiStyle.textSub(context),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showSlotDetailsModal(BuildContext context, TimetableSlot slot) {
    final isDesktop = ResponsiveWebFrame.isDesktop(context);

    Widget buildBody(BuildContext ctx) {
      return SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            isDesktop ? 20 : 16,
            20,
            20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!isDesktop) ...[
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: slot.accentColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${slot.day} • Tiết ${slot.period}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: slot.accentColor,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    slot.timeRange,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: TeacherUiStyle.textSub(context),
                    ),
                  ),
                  if (isDesktop) ...[
                    const SizedBox(width: 6),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.close, size: 18),
                      tooltip: 'Đóng',
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              Text(
                slot.subject,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (slot.topic.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  slot.topic,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: TeacherUiStyle.textSub(context),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  _buildInfoChip(
                    context,
                    icon: Icons.school_outlined,
                    label: slot.isClassSpecific
                        ? 'Lớp ${slot.className}'
                        : slot.className,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 8),
                  _buildInfoChip(
                    context,
                    icon: Icons.meeting_room_outlined,
                    label: slot.room,
                    color: Colors.teal,
                  ),
                ],
              ),
              if (slot.isClassSpecific) ...[
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        icon: const Icon(Icons.fact_check_outlined, size: 18),
                        label: const Text('Điểm danh'),
                        onPressed: () {
                          Navigator.pop(ctx);
                          _openAttendance(slot);
                        },
                      ),
                    ),
                    if (slot.isGradableSubject) ...[
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          icon: const Icon(Icons.grade_outlined, size: 18),
                          label: const Text('Sổ điểm'),
                          onPressed: () {
                            Navigator.pop(ctx);
                            _openGradebook(slot);
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ],
          ),
        ),
      );
    }

    AdaptivePortalModal.show<void>(
      context: context,
      maxWidth: 460,
      isScrollControlled: false,
      mobileBackgroundColor: Theme.of(context).colorScheme.surface,
      mobileShape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx, isDesktopModal) => isDesktopModal
          ? Material(
              color: Theme.of(ctx).colorScheme.surface,
              borderRadius: BorderRadius.circular(20),
              clipBehavior: Clip.antiAlias,
              child: buildBody(ctx),
            )
          : buildBody(ctx),
    );
  }
}
