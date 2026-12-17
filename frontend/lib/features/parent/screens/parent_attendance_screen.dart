import 'package:flutter/material.dart' as fl show Material, MaterialType;
import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/core/config/feature_flags.dart';
import 'package:ashadeep/core/widgets/responsive_web_frame.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:ashadeep/utils/constants.dart';
import 'package:ashadeep/core/services/attendance_service.dart';

class ParentAttendanceScreen extends StatefulWidget {
  final String? studentId;
  final AttendanceService? attendanceService;

  const ParentAttendanceScreen({
    super.key,
    this.studentId,
    this.attendanceService,
  });

  @override
  State<ParentAttendanceScreen> createState() => _ParentAttendanceScreenState();
}
// check điểm thi cũng như là thông tin học tập của học sinh ra sao

class _ParentAttendanceScreenState extends State<ParentAttendanceScreen> {
  final CalendarFormat _calendarFormat = CalendarFormat.month;
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;

  // Loaded Attendance Data
  Map<DateTime, String> _attendanceData = {};
  bool _isLoading = true;
  bool _hasLoaded = false;
  String? _errorMsg;

  @override
  void initState() {
    super.initState();
    _selectedDay = _focusedDay;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_hasLoaded) {
      _hasLoaded = true;
      _loadAttendance();
    }
  }

  String _normalizeStatus(String rawStatus) {
    switch (rawStatus.trim().toUpperCase()) {
      case 'PRESENT':
        return 'Present';
      case 'ABSENT':
        return 'Absent';
      case 'LATE':
        return 'Late';
      case 'LEAVE':
        return 'Leave';
      case 'HOLIDAY':
        return 'Holiday';
      default:
        return rawStatus.trim();
    }
  }

  Future<void> _loadAttendance() async {
    final routeArg = ModalRoute.of(context)?.settings.arguments;
    final resolvedId = widget.studentId ?? routeArg?.toString();
    final isDemo = ApiConstants.isDemoMode || FeatureFlags.useDemoFallback;
    if (resolvedId == null || resolvedId.isEmpty) {
      if (!isDemo) {
        if (mounted) {
          setState(() {
            _isLoading = false;
            _errorMsg = 'Không xác định được học sinh.';
          });
        }
        return;
      }
    }

    final targetStudentId =
        (resolvedId != null && resolvedId.isNotEmpty) ? resolvedId : 'student123';
    final rawData = await (widget.attendanceService ?? AttendanceService())
        .getStudentAttendance(targetStudentId);
    final normalizedData = <DateTime, String>{
      for (final entry in rawData.entries)
        entry.key: _normalizeStatus(entry.value),
    };
    if (mounted) {
      setState(() {
        _attendanceData = normalizedData;
        _isLoading = false;
      });
    }
  }

  List<String> _getEventsForDay(DateTime day) {
    final status = _attendanceData[DateTime.utc(day.year, day.month, day.day)];
    if (status != null) {
      return [_normalizeStatus(status)];
    }
    return [];
  }

  Color _getStatusColor(String status) {
    switch (_normalizeStatus(status)) {
      case 'Present':
        return AppColors.success;
      case 'Absent':
        return AppColors.error;
      case 'Holiday':
        return AppColors.warning;
      case 'Leave':
        return const Color(0xFF7E57C2); // Purple
      case 'Late':
        return const Color(0xFF42A5F5); // Blue
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveWebFrame.wrap(context, _buildScreenContent(context));
  }

  Widget _buildScreenContent(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'My Attendance',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        elevation: 0,
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMsg != null
          ? Center(
              child: Text(
                _errorMsg!,
                style: TextStyle(color: AppColors.textSecondaryOf(context)),
              ),
            )
          : SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                children: [
                  _buildAttendanceChart(),
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 20),
                    padding: const EdgeInsets.only(bottom: 20),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surface,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: fl.Material(
                      type: fl.MaterialType.transparency,
                      child: SizedBox(
                        width: double.infinity,
                        height: 380,
                        child: TableCalendar(
                          firstDay: DateTime.utc(2025, 1, 1),
                          lastDay: DateTime.utc(2030, 12, 31),
                          focusedDay: _focusedDay,
                          calendarFormat: _calendarFormat,
                          availableCalendarFormats: const {
                            CalendarFormat.month: 'Month',
                          },
                          headerStyle: HeaderStyle(
                            titleCentered: true,
                            formatButtonVisible: false,
                            titleTextStyle: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                            leftChevronIcon: Icon(
                              Icons.chevron_left_rounded,
                              color: AppColors.primaryOf(context),
                            ),
                            rightChevronIcon: Icon(
                              Icons.chevron_right_rounded,
                              color: AppColors.primaryOf(context),
                            ),
                          ),
                          selectedDayPredicate: (day) {
                            return isSameDay(_selectedDay, day);
                          },
                          onDaySelected: (selectedDay, focusedDay) {
                            if (!isSameDay(_selectedDay, selectedDay)) {
                              setState(() {
                                _selectedDay = selectedDay;
                                _focusedDay = focusedDay;
                              });
                            }
                          },
                          onPageChanged: (focusedDay) {
                            _focusedDay = focusedDay;
                          },
                          eventLoader: _getEventsForDay,
                          calendarStyle: CalendarStyle(
                            outsideDaysVisible: false,
                            todayDecoration: BoxDecoration(
                              color: AppColors.primaryOf(
                                context,
                              ).withValues(alpha: 0.3),
                              shape: BoxShape.circle,
                            ),
                            selectedDecoration: BoxDecoration(
                              color: AppColors.primaryOf(context),
                              shape: BoxShape.circle,
                            ),
                            markerDecoration: const BoxDecoration(
                              color: Colors.grey,
                              shape: BoxShape.circle,
                            ),
                          ),
                          calendarBuilders: CalendarBuilders(
                            markerBuilder: (context, date, events) {
                              if (events.isEmpty) return const SizedBox();
                              final status = events.first as String;
                              return Positioned(
                                bottom: 5,
                                child: Container(
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: _getStatusColor(status),
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 1.5,
                                    ),
                                  ),
                                  width: 8.0,
                                  height: 8.0,
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  _buildSelectedDayDetails(),
                  const SizedBox(height: 20),
                  _buildHistoryList(),
                  const SizedBox(height: 30),
                ],
              ),
            ),
    );
  }

  Widget _buildAttendanceChart() {
    int totalPresent = _attendanceData.values
        .where((s) => _normalizeStatus(s) == 'Present')
        .length;
    int totalAbsent = _attendanceData.values
        .where((s) => _normalizeStatus(s) == 'Absent')
        .length;
    int totalLate = _attendanceData.values
        .where((s) => _normalizeStatus(s) == 'Late')
        .length;
    int totalDays = totalPresent + totalAbsent + totalLate;
    double presentPercent = totalDays == 0
        ? 0
        : (totalPresent / totalDays) * 100;

    return Container(
      margin: const EdgeInsets.all(20),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Overall",
                    style: TextStyle(
                      color: AppColors.textSecondaryOf(context),
                      fontSize: 14,
                    ),
                  ),
                  Text(
                    "${presentPercent.toStringAsFixed(0)}%",
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 32,
                      color: AppColors.textPrimaryOf(context),
                    ),
                  ),
                  Text(
                    "Attendance",
                    style: TextStyle(
                      color: AppColors.textSecondaryOf(context),
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
              SizedBox(
                height: 100,
                width: 100,
                child: PieChart(
                  PieChartData(
                    sectionsSpace: 0,
                    centerSpaceRadius: 35,
                    sections: [
                      PieChartSectionData(
                        color: AppColors.success,
                        value: totalPresent.toDouble(),
                        title: '',
                        radius: 15,
                        showTitle: false,
                      ),
                      PieChartSectionData(
                        color: AppColors.error,
                        value: totalAbsent.toDouble(),
                        title: '',
                        radius: 15,
                        showTitle: false,
                      ),
                      if (totalLate > 0)
                        PieChartSectionData(
                          color: const Color(0xFF42A5F5),
                          value: totalLate.toDouble(),
                          title: '',
                          radius: 15,
                          showTitle: false,
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildLegendItem("Present", "$totalPresent", AppColors.success),
              _buildLegendItem("Absent", "$totalAbsent", AppColors.error),
              _buildLegendItem("Late", "$totalLate", const Color(0xFF42A5F5)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLegendItem(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 16,
              color: color,
            ),
          ),
          Text(
            label,
            style: TextStyle(color: color.withValues(alpha: 0.8), fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryList() {
    final historyEvents =
        _attendanceData.entries
            .where((e) {
              final s = _normalizeStatus(e.value);
              return s == 'Absent' || s == 'Late' || s == 'Leave';
            })
            .toList()
          ..sort((a, b) => b.key.compareTo(a.key));

    if (historyEvents.isEmpty) return const SizedBox();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Needs Attention", style: AppTextStyles.heading2(context)),
          const SizedBox(height: 12),
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: historyEvents.length,
            itemBuilder: (context, index) {
              final entry = historyEvents[index];
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.borderOf(context)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: _getStatusColor(
                          entry.value,
                        ).withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        entry.value == 'Absent'
                            ? Icons.close_rounded
                            : Icons.access_time_rounded,
                        color: _getStatusColor(entry.value),
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            DateFormat('d MMMM y').format(entry.key),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          Text(
                            DateFormat('EEEE').format(entry.key),
                            style: TextStyle(
                              color: AppColors.textSecondaryOf(context),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: _getStatusColor(
                          entry.value,
                        ).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        entry.value,
                        style: TextStyle(
                          color: _getStatusColor(entry.value),
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSelectedDayDetails() {
    if (_selectedDay == null) return const SizedBox();

    final events = _getEventsForDay(_selectedDay!);
    final formattedDate = DateFormat('EEEE, d MMMM y').format(_selectedDay!);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gradientColors = isDark
        ? [
            const Color(0xFF5C6BC0).withValues(alpha: 0.8),
            const Color(0xFF3949AB).withValues(alpha: 0.8),
          ]
        : [
            AppColors.primary.withValues(alpha: 0.8),
            const Color(0xFF0D1454).withValues(alpha: 0.8),
          ];

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradientColors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            formattedDate,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 18,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 10),
          if (events.isNotEmpty)
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.circle,
                    size: 10,
                    color: _getStatusColor(events.first),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  events.first,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 20,
                  ),
                ),
              ],
            )
          else
            Text(
              'No records for this day.',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.8),
                fontStyle: FontStyle.italic,
              ),
            ),
        ],
      ),
    );
  }
}
