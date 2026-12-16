import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/core/widgets/responsive_web_frame.dart';
import 'package:ashadeep/utils/constants.dart';

class StudentPerformanceScreen extends StatefulWidget {
  const StudentPerformanceScreen({super.key});

  @override
  State<StudentPerformanceScreen> createState() =>
      _StudentPerformanceScreenState();
}

class _StudentPerformanceScreenState extends State<StudentPerformanceScreen> {
  String _selectedClass = '3-A';

  // Dữ liệu mẫu theo lớp
  final Map<String, Map<String, dynamic>> _classData = {
    '3-A': {
      'subjects': {
        'Toán': 0.85,
        'Tiếng Việt': 0.78,
        'Tiếng Anh': 0.90,
        'Khoa học': 0.72,
      },
      'stats': {'toppers': '5', 'average': '82%', 'failed': '1'},
      'leaderboard': [
        {'name': 'Nguyễn Minh Anh', 'score': '98%', 'rank': 1},
        {'name': 'Trần Gia Bảo', 'score': '96%', 'rank': 2},
        {'name': 'Lê Hoàng Nam', 'score': '94%', 'rank': 3},
      ],
    },
    '3-B': {
      'subjects': {
        'Toán': 0.75,
        'Tiếng Việt': 0.80,
        'Tiếng Anh': 0.85,
        'Khoa học': 0.70,
      },
      'stats': {'toppers': '3', 'average': '76%', 'failed': '2'},
      'leaderboard': [
        {'name': 'Phạm Ngọc Hân', 'score': '95%', 'rank': 1},
        {'name': 'Võ Đức Anh', 'score': '92%', 'rank': 2},
        {'name': 'Đặng Thu Trang', 'score': '89%', 'rank': 3},
      ],
    },
    '4-A': {
      'subjects': {
        'Toán': 0.70,
        'Tiếng Việt': 0.75,
        'Tiếng Anh': 0.88,
        'Khoa học': 0.80,
      },
      'stats': {'toppers': '4', 'average': '74%', 'failed': '3'},
      'leaderboard': [
        {'name': 'Hoàng Minh Khôi', 'score': '93%', 'rank': 1},
        {'name': 'Bùi Thảo Vy', 'score': '90%', 'rank': 2},
        {'name': 'Đỗ Quang Huy', 'score': '87%', 'rank': 3},
      ],
    },
  };

  @override
  Widget build(BuildContext context) {
    return ResponsiveWebFrame.wrap(context, _buildScreenContent(context));
  }

  Widget _buildScreenContent(BuildContext context) {
    final data = _classData[_selectedClass]!;
    final subjects = data['subjects'] as Map<String, double>;
    final stats = data['stats'] as Map<String, String>;
    final leaderboard = data['leaderboard'] as List<Map<String, dynamic>>;

    return Scaffold(
      backgroundColor: AppColors.backgroundOf(context),
      appBar: AppBar(
        title: const Text('Phân tích kết quả học tập'),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Class Filter Dropdown
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(12),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _selectedClass,
                  isExpanded: true,
                  icon: Icon(
                    Icons.arrow_drop_down,
                    color: AppColors.primaryOf(context),
                  ),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimaryOf(context),
                  ),
                  items: _classData.keys.map((String value) {
                    return DropdownMenuItem<String>(
                      value: value,
                      child: Text('Tổng quan lớp $value'),
                    );
                  }).toList(),
                  onChanged: (newValue) {
                    setState(() {
                      _selectedClass = newValue!;
                    });
                  },
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Charts
            _buildPerformanceCard(
              context: context,
              title: 'Kết quả theo môn học',
              child: Column(
                children: subjects.entries.map((entry) {
                  return _buildBarChart(
                    context: context,
                    label: entry.key,
                    value: entry.value,
                    color: _getColorForSubject(entry.key),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 16),

            // Stats
            _buildPerformanceCard(
              context: context,
              title: 'Kỳ kiểm tra gần nhất: Giữa kỳ',
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildCircleStat(
                    'Xuất sắc',
                    stats['toppers']!,
                    AppColors.warning,
                  ),
                  _buildCircleStat(
                    'Trung bình',
                    stats['average']!,
                    AppColors.primaryOf(context),
                  ),
                  _buildCircleStat(
                    'Chưa đạt',
                    stats['failed']!,
                    AppColors.error,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Leaderboard
            Text('Học sinh tiêu biểu', style: AppTextStyles.heading2(context)),
            const SizedBox(height: 12),
            ...leaderboard.map(
              (student) => _buildStudentRankItem(
                context,
                student['rank'],
                student['name'],
                student['score'],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _getColorForSubject(String subject) {
    switch (subject) {
      case 'Toán':
        return AppColors.primary;
      case 'Tiếng Việt':
        return AppColors.success;
      case 'Tiếng Anh':
        return AppColors.warning;
      case 'Khoa học':
        return AppColors.secondary;
      default:
        return AppColors.lightTextTertiary;
    }
  }

  Widget _buildPerformanceCard({
    required BuildContext context,
    required String title,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }

  Widget _buildBarChart({
    required BuildContext context,
    required String label,
    required double value,
    required Color color,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Row(
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                Container(
                  height: 10,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceAltOf(context),
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
                FractionallySizedBox(
                  widthFactor: value,
                  child: Container(
                    height: 10,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            '${(value * 100).toInt()}%',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCircleStat(String label, String value, Color color) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withValues(alpha: 0.1),
          ),
          child: Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: AppColors.textTertiaryOf(context),
          ),
        ),
      ],
    );
  }

  Widget _buildStudentRankItem(
    BuildContext context,
    int rank,
    String name,
    String score,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderOf(context)),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: rank == 1
                  ? AppColors.warning
                  : (rank == 2 ? AppColors.lightSilver : AppColors.secondary),
              shape: BoxShape.circle,
            ),
            child: Text(
              '#$rank',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 16),
          CircleAvatar(
            backgroundColor: AppColors.primaryOf(context),
            radius: 20,
            child: const Icon(Icons.person, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              name,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          Text(
            score,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: AppColors.success,
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }
}
