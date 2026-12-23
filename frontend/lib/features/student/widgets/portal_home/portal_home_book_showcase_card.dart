import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/utils/constants.dart';
import 'package:ashadeep/features/student/screens/student_book_detail_screen.dart';
import 'package:ashadeep/features/student/widgets/games/student_portal_games_section.dart';

class DesktopBookShowcaseCard extends StatefulWidget {
  final Map<String, dynamic> data;

  const DesktopBookShowcaseCard({super.key, required this.data});

  @override
  State<DesktopBookShowcaseCard> createState() =>
      _DesktopBookShowcaseCardState();
}

class _DesktopBookShowcaseCardState extends State<DesktopBookShowcaseCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final data = widget.data;
    final title = (data['title'] ?? 'Sách học').toString().trim();
    final subject = (data['subjectName'] ?? data['subject'] ?? 'Học liệu')
        .toString()
        .trim();
    final teacher = (data['teacherName'] ?? '').toString().trim();
    final files = data['files'];
    final firstFile = (files is List && files.isNotEmpty && files.first is Map)
        ? Map<String, dynamic>.from(files.first as Map)
        : null;
    final pageCount =
        (data['pageCount'] ?? firstFile?['pageCount'])?.toString().trim() ?? '';
    final (startColor, endColor) = subjectGradient(subject);

    final metaParts = <String>[
      if (teacher.isNotEmpty) teacher,
      if (pageCount.isNotEmpty) '$pageCount trang',
    ];
    final metaLine = metaParts.isNotEmpty
        ? metaParts.join(', ')
        : 'Sách giáo khoa điện tử';

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => StudentBookDetailScreen(data: data),
            ),
          ),
          borderRadius: BorderRadius.circular(10),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: _hovered ? startColor : theme.dividerColor,
                width: _hovered ? 1.5 : 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: _hovered
                      ? startColor.withValues(alpha: 0.18)
                      : Colors.black.withValues(alpha: isDark ? 0.2 : 0.05),
                  blurRadius: _hovered ? 18 : 8,
                  offset: Offset(0, _hovered ? 6 : 3),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: 118,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        AnimatedScale(
                          scale: _hovered ? 1.04 : 1.0,
                          duration: const Duration(milliseconds: 200),
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [startColor, endColor],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                            ),
                          ),
                        ),
                        // Gáy sách dọc bên trái tạo chiều sâu thị giác
                        Positioned(
                          top: 0,
                          bottom: 0,
                          left: 0,
                          width: 11,
                          child: Container(
                            color: Colors.black.withValues(alpha: 0.22),
                          ),
                        ),
                        Positioned(
                          right: -8,
                          bottom: -10,
                          child: Icon(
                            Icons.menu_book_rounded,
                            size: 74,
                            color: Colors.white.withValues(alpha: 0.20),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Flexible(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: 0.22,
                                        ),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        subject.toUpperCase(),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(
                                        alpha: 0.25,
                                      ),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: const Text(
                                      'SGK SỐ',
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                subject,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  height: 1.2,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(13),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: _hovered
                                ? startColor
                                : AppColors.textPrimaryOf(context),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                metaLine,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondaryOf(context),
                                ),
                              ),
                            ),
                            Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 12,
                              color: _hovered
                                  ? startColor
                                  : AppColors.textSecondaryOf(context),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
