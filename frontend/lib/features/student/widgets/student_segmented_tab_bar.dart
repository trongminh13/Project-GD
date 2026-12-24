import 'package:material_ui/material_ui.dart';

@immutable
class StudentSegmentedTab {
  final String value;
  final String label;
  final String? supportingLabel;
  final bool highlightSupportingLabel;

  const StudentSegmentedTab({
    required this.value,
    required this.label,
    this.supportingLabel,
    this.highlightSupportingLabel = false,
  });
}

/// Navy segmented tabs shared by student filters and selectors.
class StudentSegmentedTabBar extends StatelessWidget {
  final List<StudentSegmentedTab> tabs;
  final String selectedValue;
  final ValueChanged<String> onChanged;
  final String? keyPrefix;
  final double minTabWidth;
  final double maxTabWidth;
  final bool equalWidth;

  const StudentSegmentedTabBar({
    super.key,
    required this.tabs,
    required this.selectedValue,
    required this.onChanged,
    this.keyPrefix,
    this.minTabWidth = 96,
    this.maxTabWidth = double.infinity,
    this.equalWidth = false,
  }) : assert(tabs.length > 0);

  static const BorderRadius _radius = BorderRadius.all(Radius.circular(8));
  static const Color _barColor = Color(0xFF352B80);
  static const Color _selectedColor = Color(0xFF281D72);

  @override
  Widget build(BuildContext context) {
    final hasSupportingLabels = tabs.any((tab) => tab.supportingLabel != null);
    final tabHeight = hasSupportingLabels ? 68.0 : 48.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : minTabWidth * tabs.length;
        final direction = Directionality.of(context);
        final textScaler = MediaQuery.textScalerOf(context);
        double measureText(String text, TextStyle style) {
          final painter = TextPainter(
            text: TextSpan(text: text, style: style),
            textDirection: direction,
            textScaler: textScaler,
            maxLines: 1,
          )..layout();
          return painter.width;
        }

        const labelStyle = TextStyle(fontSize: 13, fontWeight: FontWeight.w800);
        const supportingStyle = TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
        );
        final preferredWidths = tabs.map((tab) {
          final labelWidth = measureText(tab.label, labelStyle);
          final supportingWidth = tab.supportingLabel == null
              ? 0.0
              : measureText(tab.supportingLabel!, supportingStyle) +
                    (tab.highlightSupportingLabel ? 10 : 0);
          return ((labelWidth > supportingWidth
                      ? labelWidth
                      : supportingWidth) +
                  24)
              .clamp(minTabWidth, maxTabWidth)
              .toDouble();
        }).toList();
        final preferredTotal = preferredWidths.fold<double>(
          0,
          (total, width) => total + width,
        );
        final extraWidth = preferredTotal < availableWidth
            ? (availableWidth - preferredTotal) / tabs.length
            : 0.0;
        final tabWidths = equalWidth
            ? List<double>.filled(tabs.length, availableWidth / tabs.length)
            : preferredWidths
                  .map(
                    (width) =>
                        (width + extraWidth).clamp(0, maxTabWidth).toDouble(),
                  )
                  .toList();
        final rowMinWidth = equalWidth
            ? availableWidth
            : tabWidths.fold<double>(0, (total, width) => total + width);

        return Container(
          decoration: const BoxDecoration(
            color: _barColor,
            borderRadius: _radius,
          ),
          child: Padding(
            // Reserve room for the selected tab's raised treatment so the
            // horizontal viewport does not clip it at the top edge.
            padding: const EdgeInsets.only(top: 5),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: rowMinWidth > availableWidth
                      ? rowMinWidth
                      : availableWidth,
                ),
                child: Row(
                  children: List.generate(tabs.length, (index) {
                    final tab = tabs[index];
                    final isSelected = tab.value == selectedValue;
                    final radius = BorderRadius.horizontal(
                      left: index == 0 ? const Radius.circular(8) : Radius.zero,
                      right: index == tabs.length - 1
                          ? const Radius.circular(8)
                          : Radius.zero,
                    );

                    return Transform.translate(
                      offset: Offset(0, isSelected ? -5 : 0),
                      child: SizedBox(
                        width: tabWidths[index],
                        child: Semantics(
                          button: true,
                          selected: isSelected,
                          child: Material(
                            color: isSelected
                                ? _selectedColor
                                : _barColor.withValues(alpha: 0.15),
                            borderRadius: radius,
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              key: keyPrefix == null
                                  ? null
                                  : Key('$keyPrefix$index'),
                              onTap: () => onChanged(tab.value),
                              borderRadius: radius,
                              child: Container(
                                height: tabHeight,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  border: Border(
                                    top: BorderSide(
                                      color: isSelected
                                          ? Colors.amberAccent
                                          : Colors.transparent,
                                      width: 2.5,
                                    ),
                                    right: BorderSide(
                                      color: Colors.white.withValues(
                                        alpha: 0.14,
                                      ),
                                    ),
                                  ),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        tab.label,
                                        maxLines: 1,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                    if (tab.supportingLabel != null) ...[
                                      const SizedBox(height: 4),
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (tab
                                                .highlightSupportingLabel) ...[
                                              Container(
                                                width: 6,
                                                height: 6,
                                                decoration: const BoxDecoration(
                                                  color: Colors.amberAccent,
                                                  shape: BoxShape.circle,
                                                ),
                                              ),
                                              const SizedBox(width: 4),
                                            ],
                                            Text(
                                              tab.supportingLabel!,
                                              maxLines: 1,
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                fontWeight:
                                                    tab.highlightSupportingLabel
                                                    ? FontWeight.w700
                                                    : FontWeight.w600,
                                                color: Colors.white.withValues(
                                                  alpha:
                                                      tab.highlightSupportingLabel
                                                      ? 1
                                                      : 0.7,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
