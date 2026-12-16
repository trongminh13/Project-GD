import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/core/models/markbook.dart';
import 'package:ashadeep/core/theme/app_colors.dart';

/// Sổ điểm điện tử dạng bảng lưới ô vuông / ô chữ nhật chuẩn học bạ Việt Nam
class MarksGridTableView extends StatelessWidget {
  final StudentMarkbook markbook;
  final String level;
  final int selectedSemester; // 1: HK1, 2: HK2, 3: Cả năm

  const MarksGridTableView({
    super.key,
    required this.markbook,
    required this.level,
    required this.selectedSemester,
  });

  String _classifyScore(double? avg) {
    if (avg == null) return 'Chưa có điểm';
    if (avg >= 8.0) return 'Tốt';
    if (avg >= 6.5) return 'Khá';
    if (avg >= 5.0) return 'Đạt';
    return 'Chưa đạt';
  }

  String _fmtComponentScore(double? score) {
    if (score == null) return '-';
    if ((score - score.roundToDouble()).abs() < 1e-6) {
      return score.toInt().toString();
    }
    return score.toStringAsFixed(1);
  }

  String _fmtAvgScore(double? score) {
    if (score == null) return '-';
    return score.toStringAsFixed(1);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final headerBg = theme.colorScheme.primary;
    final headerFg = theme.colorScheme.onPrimary;
    final borderColor = isDark
        ? theme.colorScheme.outlineVariant
        : const Color(0xFFD0D7DE);
    final evenRowBg = theme.colorScheme.surface;
    final oddRowBg = isDark
        ? theme.colorScheme.surfaceContainerLowest
        : const Color(0xFFF4F6F9);

    if (selectedSemester == 3) {
      return _buildYearSummaryTable(
        context: context,
        headerBg: headerBg,
        headerFg: headerFg,
        borderColor: borderColor,
        evenRowBg: evenRowBg,
        oddRowBg: oddRowBg,
      );
    }

    final semLabel = selectedSemester == 2 ? 'HK2' : 'HK1';
    final columnWidths = <int, TableColumnWidth>{
      0: const FlexColumnWidth(1.7),
      1: const FlexColumnWidth(2.4),
      2: const FlexColumnWidth(1.0),
      3: const FlexColumnWidth(1.0),
      4: const FlexColumnWidth(1.0),
      5: const FlexColumnWidth(1.0),
      6: const FlexColumnWidth(1.2),
    };

    final rows = <TableRow>[
      _buildHeaderRow(
        headers: [
          'Môn học',
          'Điểm TX ($semLabel)',
          'Giữa kỳ',
          'Cuối kỳ',
          'ĐTB $semLabel',
          'ĐTB Năm',
          'Xếp loại',
        ],
        headerBg: headerBg,
        headerFg: headerFg,
      ),
      ...markbook.subjects.asMap().entries.map((entry) {
        final index = entry.key;
        final s = entry.value;
        final sem = selectedSemester == 2 ? s.semester2 : s.semester1;
        final isNarrative =
            markbook.isNarrativeOnly ||
            (sem != null && sem.avg == null && sem.ckScore == null);
        final hasNarrativeResult =
            isNarrative && (sem != null || s.academicClassification != null);

        final calculatedYearAvg =
            s.yearAvg ??
            (s.semester1?.avg != null && s.semester2?.avg != null
                ? ((s.semester1!.avg! + 2 * s.semester2!.avg!) / 3.0)
                : null);

        final gkStr = isNarrative
            ? (hasNarrativeResult ? 'Đ' : '-')
            : _fmtComponentScore(sem?.gkScore);
        final ckStr = isNarrative
            ? (hasNarrativeResult ? 'Đ' : '-')
            : _fmtComponentScore(sem?.ckScore);
        final avgStr = isNarrative
            ? (hasNarrativeResult ? 'Đ' : '-')
            : _fmtAvgScore(sem?.avg);
        final yearStr = isNarrative
            ? (hasNarrativeResult ? 'Đ' : '-')
            : _fmtAvgScore(calculatedYearAvg);
        final classStr = sem?.avg != null
            ? _classifyScore(sem!.avg)
            : (isNarrative
                  ? (s.academicClassification ?? 'Đạt')
                  : 'Chưa có điểm');

        final rowBg = index.isEven ? evenRowBg : oddRowBg;

        return TableRow(
          decoration: BoxDecoration(color: rowBg),
          children: [
            _buildTextCell(
              s.subjectName,
              alignment: Alignment.centerLeft,
              fontWeight: FontWeight.w600,
              color: AppColors.textMainOf(context),
            ),
            _buildTxSubCells(
              context: context,
              scores: sem?.txScores ?? const [],
              isNarrative: isNarrative,
              hasNarrativeResult: hasNarrativeResult,
              borderColor: borderColor,
            ),
            _buildTextCell(gkStr, color: AppColors.textMainOf(context)),
            _buildTextCell(ckStr, color: AppColors.textMainOf(context)),
            _buildTextCell(
              avgStr,
              fontWeight: FontWeight.bold,
              color: sem?.avg != null ? headerBg : AppColors.textSub,
            ),
            _buildTextCell(
              yearStr,
              fontWeight: FontWeight.bold,
              color: calculatedYearAvg != null ? headerBg : AppColors.textSub,
            ),
            _buildTextCell(
              classStr,
              fontWeight: FontWeight.w600,
              fontSize: 11.5,
              color: AppColors.textMainOf(context),
            ),
          ],
        );
      }),
    ];

    return _buildResponsiveGridShell(
      borderColor: borderColor,
      minWidth: 740,
      columnWidths: columnWidths,
      rows: rows,
    );
  }

  Widget _buildYearSummaryTable({
    required BuildContext context,
    required Color headerBg,
    required Color headerFg,
    required Color borderColor,
    required Color evenRowBg,
    required Color oddRowBg,
  }) {
    final columnWidths = <int, TableColumnWidth>{
      0: const FlexColumnWidth(2.0),
      1: const FlexColumnWidth(1.1),
      2: const FlexColumnWidth(1.2),
      3: const FlexColumnWidth(1.2),
      4: const FlexColumnWidth(1.4),
    };

    final rows = <TableRow>[
      _buildHeaderRow(
        headers: [
          'Môn học',
          'ĐTB HK1',
          'ĐTB HK2 (x2)',
          'ĐTB Cả năm',
          'Xếp loại Cả năm',
        ],
        headerBg: headerBg,
        headerFg: headerFg,
      ),
      ...markbook.subjects.asMap().entries.map((entry) {
        final index = entry.key;
        final s = entry.value;
        final calculatedYearAvg =
            s.yearAvg ??
            (s.semester1?.avg != null && s.semester2?.avg != null
                ? ((s.semester1!.avg! + 2 * s.semester2!.avg!) / 3.0)
                : null);
        final classStr =
            s.academicClassification ??
            (calculatedYearAvg != null
                ? _classifyScore(calculatedYearAvg)
                : 'Đạt');
        final rowBg = index.isEven ? evenRowBg : oddRowBg;

        return TableRow(
          decoration: BoxDecoration(color: rowBg),
          children: [
            _buildTextCell(
              s.subjectName,
              alignment: Alignment.centerLeft,
              fontWeight: FontWeight.w600,
              color: AppColors.textMainOf(context),
            ),
            _buildTextCell(
              _fmtAvgScore(s.semester1?.avg),
              color: AppColors.textMainOf(context),
            ),
            _buildTextCell(
              _fmtAvgScore(s.semester2?.avg),
              color: AppColors.textMainOf(context),
            ),
            _buildTextCell(
              _fmtAvgScore(calculatedYearAvg),
              fontWeight: FontWeight.bold,
              color: calculatedYearAvg != null ? headerBg : AppColors.textSub,
            ),
            _buildTextCell(
              classStr,
              fontWeight: FontWeight.w600,
              fontSize: 11.5,
              color: AppColors.textMainOf(context),
            ),
          ],
        );
      }),
    ];

    return _buildResponsiveGridShell(
      borderColor: borderColor,
      minWidth: 560,
      columnWidths: columnWidths,
      rows: rows,
    );
  }

  Widget _buildResponsiveGridShell({
    required Color borderColor,
    required double minWidth,
    required Map<int, TableColumnWidth> columnWidths,
    required List<TableRow> rows,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.hasBoundedWidth ? constraints.maxWidth : minWidth;
        final tableWidth = math.max(maxW, minWidth);

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: tableWidth,
            child: Table(
              columnWidths: columnWidths,
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              border: TableBorder.all(color: borderColor, width: 1),
              children: rows,
            ),
          ),
        );
      },
    );
  }

  TableRow _buildHeaderRow({
    required List<String> headers,
    required Color headerBg,
    required Color headerFg,
  }) {
    return TableRow(
      decoration: BoxDecoration(color: headerBg),
      children: headers.map((title) {
        return Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          alignment: Alignment.center,
          child: Text(
            title,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: headerFg,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildTextCell(
    String text, {
    Alignment alignment = Alignment.center,
    FontWeight fontWeight = FontWeight.w500,
    double fontSize = 12,
    Color? color,
  }) {
    return Container(
      constraints: const BoxConstraints(minHeight: 38),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      alignment: alignment,
      child: Text(
        text,
        textAlign: alignment == Alignment.centerLeft
            ? TextAlign.left
            : TextAlign.center,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: fontWeight,
          color: color,
        ),
      ),
    );
  }

  Widget _buildTxSubCells({
    required BuildContext context,
    required List<double?> scores,
    required bool isNarrative,
    required bool hasNarrativeResult,
    required Color borderColor,
  }) {
    final textColor = AppColors.textMainOf(context);
    if (scores.isEmpty) {
      return _buildTextCell(
        isNarrative && hasNarrativeResult ? 'Đ' : '-',
        color: textColor,
      );
    }

    return SizedBox(
      height: 38,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: scores.asMap().entries.map((entry) {
          final i = entry.key;
          final val = entry.value;
          final label = isNarrative ? 'Đ' : _fmtComponentScore(val);
          return Expanded(
            child: Container(
              alignment: Alignment.center,
              decoration: i < scores.length - 1
                  ? BoxDecoration(
                      border: Border(
                        right: BorderSide(color: borderColor, width: 1),
                      ),
                    )
                  : null,
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: textColor,
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
