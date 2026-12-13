import 'package:flutter/material.dart';

import '../../../../core/ads/ad_mob_service.dart';
import '../../../../core/app_theme.dart';
import '../../domain/entities/case_step_entity.dart';
import '../../domain/entities/step_branch.dart';
import '../widgets/step_palette.dart';

/// Dark design tokens shared by the step and branch detail pages.
class LegalTheme {
  const LegalTheme._();

  static Color get background => AppColors.background;
  static Color get surface => AppColors.surface;
  static Color get surfaceRaised => AppColors.raisedSurface;
  static Color get hairline => AppColors.border;
  static Color get textPrimary => AppColors.textPrimary;
  static Color get textSecondary => AppColors.textSecondary;
  static Color get textMuted => AppColors.textMuted;

  /// Outcome colours for a branch: accepting, rejecting, escalating.
  static Color branchColor(String title) {
    if (title.contains('قبول')) return AppColors.success;
    if (title.contains('رفض')) return AppColors.danger;
    if (title.contains('استئناف') || title.contains('طعن')) {
      return AppColors.warning;
    }
    return AppColors.folderAccent(0);
  }

  /// A dark-tinted surface that still reads as "tinted" under a strong accent.
  static Color tint(Color color) =>
      Color.alphaBlend(color.withValues(alpha: 0.14), surface);

  static BoxDecoration card(Color accent) => BoxDecoration(
    color: surface,
    borderRadius: BorderRadius.circular(20),
    border: Border.all(color: accent.withValues(alpha: 0.32)),
    boxShadow: [
      BoxShadow(
        color: accent.withValues(alpha: 0.16),
        blurRadius: 18,
        offset: const Offset(0, 6),
      ),
    ],
  );
}

class StepDetailScreen extends StatefulWidget {
  final String caseName;
  final List<CaseStepEntity> steps;
  final int initialStepIndex;

  StepDetailScreen({
    super.key,
    required this.caseName,
    required this.steps,
    required this.initialStepIndex,
  }) : assert(steps.isNotEmpty),
       assert(initialStepIndex >= 0 && initialStepIndex < steps.length);

  @override
  State<StepDetailScreen> createState() => _StepDetailScreenState();
}

class _StepDetailScreenState extends State<StepDetailScreen> {
  late int _currentStepIndex;
  int _selectedBranchIndex = 0;

  @override
  void initState() {
    super.initState();
    _currentStepIndex = widget.initialStepIndex;
  }

  @override
  Widget build(BuildContext context) {
    final step = widget.steps[_currentStepIndex];
    final hasBranches = step.branches.isNotEmpty;
    final safeBranchIndex = _selectedBranchIndex.clamp(
      0,
      hasBranches ? step.branches.length - 1 : 0,
    );

    // The bullets under "خصائص وإجراءات المسار": the ones of the selected
    // branch, or a list derived from the step prose when it has no branching.
    final items = hasBranches
        ? step.branches[safeBranchIndex].subSteps
        : _stepsFromProse(step);

    return rebuildWithAppTheme((context) {
      final accent = StepPalette.of(
        step.stepNumber,
        isLight: AppThemeController.isLight.value,
      );
      return Scaffold(
        backgroundColor: LegalTheme.background,
        appBar: AppBar(
          backgroundColor: LegalTheme.background,
          surfaceTintColor: Colors.transparent,
          foregroundColor: LegalTheme.textPrimary,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: true,
          title: Text(
            'تفاصيل المرحلة',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 17,
              color: LegalTheme.textPrimary,
            ),
          ),
          actions: const [ThemeToggleButton()],
        ),
        body: Directionality(
          textDirection: TextDirection.rtl,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 36),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _header(accent),
                    const SizedBox(height: 13),
                    _stepsCard(
                      step: step,
                      items: items,
                      selectedIndex: safeBranchIndex,
                      accent: accent,
                      onBranchSelected: hasBranches && step.branches.length > 1
                          ? (index) =>
                                setState(() => _selectedBranchIndex = index)
                          : null,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        bottomNavigationBar: Directionality(
          textDirection: TextDirection.rtl,
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [_stepNavigation(accent), const AdMobBanner()],
            ),
          ),
        ),
      );
    });
  }

  void _showStep(int index) {
    setState(() {
      _currentStepIndex = index;
      _selectedBranchIndex = 0;
    });
  }

  Widget _stepNavigation(StepAccent accent) {
    if (widget.steps.length < 2) return const SizedBox.shrink();

    final hasPrevious = _currentStepIndex > 0;
    final hasNext = _currentStepIndex < widget.steps.length - 1;

    return Container(
      decoration: BoxDecoration(
        color: LegalTheme.surface,
        border: Border(
          top: BorderSide(color: accent.color.withValues(alpha: 0.22)),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: AppThemeController.isLight.value ? 0.04 : 0.16,
            ),
            blurRadius: 16,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: TextButton(
                onPressed: hasPrevious
                    ? () => _showStep(_currentStepIndex - 1)
                    : null,
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text('السابقة'),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
              decoration: BoxDecoration(
                color: accent.color.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: accent.color.withValues(alpha: 0.22)),
              ),
              child: Text(
                '${_currentStepIndex + 1} من ${widget.steps.length}',
                style: TextStyle(
                  color: LegalTheme.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Expanded(
              child: TextButton(
                onPressed: hasNext
                    ? () => _showStep(_currentStepIndex + 1)
                    : null,
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text('التالية'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// When a step has no branches at all we still need bullets, so we split its
  /// own description into sentences.
  List<String> _stepsFromProse(CaseStepEntity step) {
    if (step.branches.isNotEmpty) return const [];
    return step.shortDescription
        .split(RegExp(r'(?<=[.!؟۔?])|\n+'))
        .map((e) => e.trim())
        .where((e) => e.length > 10)
        .toList();
  }

  Widget _header(StepAccent accent) {
    final step = widget.steps[_currentStepIndex];
    final progress = (_currentStepIndex + 1) / widget.steps.length;
    final isLight = AppThemeController.isLight.value;
    final deepAccent = Color.lerp(
      accent.color,
      const Color(0xFF101827),
      isLight ? 0.24 : 0.34,
    )!;

    return Container(
      key: const ValueKey('step-detail-header'),
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [accent.color, deepAccent],
        ),
        borderRadius: BorderRadius.circular(19),
        boxShadow: [
          BoxShadow(
            color: deepAccent.withValues(alpha: isLight ? 0.18 : 0.28),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(19),
        child: Stack(
          children: [
            Positioned(
              left: -28,
              bottom: -44,
              child: Icon(
                accent.icon,
                size: 118,
                color: Colors.white.withValues(alpha: 0.06),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.22),
                          ),
                        ),
                        child: Icon(accent.icon, color: Colors.white, size: 18),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'المرحلة ${step.stepNumber}',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.86),
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.2),
                          ),
                        ),
                        child: Text(
                          '${_currentStepIndex + 1} / ${widget.steps.length}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'القضية',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.72),
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    widget.caseName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    step.title,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      height: 1.25,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  if (widget.steps.length > 1) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Text(
                          'التقدم في المراحل',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.8),
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${(progress * 100).round()}%',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 3,
                        backgroundColor: Colors.white.withValues(alpha: 0.2),
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          Colors.white,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stepsCard({
    required CaseStepEntity step,
    required List<String> items,
    required int selectedIndex,
    required StepAccent accent,
    void Function(int index)? onBranchSelected,
  }) {
    final branch = step.branches.isEmpty ? null : step.branches[selectedIndex];
    final countLabel = items.length == 1
        ? 'إجراء واحد'
        : '${items.length} إجراءات';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (onBranchSelected != null) ...[
          _sectionHeading(
            title: 'المسارات القانونية',
            count: '${step.branches.length} مسارات',
            icon: Icons.alt_route_rounded,
            accent: accent.color,
          ),
          const SizedBox(height: 12),
          _BranchSelector(
            branches: step.branches,
            selectedIndex: selectedIndex,
            onSelect: onBranchSelected,
          ),
          const SizedBox(height: 14),
          if (branch != null) ...[
            _branchSummary(branch),
            const SizedBox(height: 16),
          ],
        ] else if (branch != null && branch.title.isNotEmpty) ...[
          _branchSummary(branch),
          const SizedBox(height: 16),
        ],
        _sectionHeading(
          title: 'خطوات التنفيذ',
          count: countLabel,
          icon: Icons.fact_check_outlined,
          accent: accent.color,
          iconKey: const ValueKey('steps-heading-icon'),
        ),
        const SizedBox(height: 14),
        if (items.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
            decoration: BoxDecoration(
              color: LegalTheme.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: LegalTheme.hairline),
            ),
            child: Column(
              children: [
                Icon(
                  Icons.playlist_add_check_circle_outlined,
                  color: accent.color.withValues(alpha: 0.7),
                  size: 34,
                ),
                const SizedBox(height: 10),
                Text(
                  'لا توجد إجراءات مسجلة لهذه المرحلة بعد',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: LegalTheme.textSecondary,
                    fontSize: 14,
                    height: 1.6,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          )
        else
          ...items.asMap().entries.map(
            (entry) => _StepTile(
              index: entry.key + 1,
              text: entry.value,
              accent: accent.color,
            ),
          ),
      ],
    );
  }

  Widget _sectionHeading({
    required String title,
    required String count,
    required IconData icon,
    required Color accent,
    Key? iconKey,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      decoration: BoxDecoration(
        color: LegalTheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: LegalTheme.hairline),
      ),
      child: Row(
        children: [
          Container(
            key: iconKey,
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.11),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: accent.withValues(alpha: 0.22)),
            ),
            child: Icon(icon, color: accent, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: LegalTheme.textPrimary,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.09),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: accent.withValues(alpha: 0.2)),
            ),
            child: Text(
              count,
              style: TextStyle(
                color: accent,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _branchSummary(StepBranch branch) {
    final accent = LegalTheme.branchColor(branch.title);
    final description = branch.description.trim();

    return Container(
      key: const ValueKey('selected-branch-summary'),
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          accent.withValues(
            alpha: AppThemeController.isLight.value ? 0.06 : 0.1,
          ),
          LegalTheme.surface,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              Icons.account_balance_outlined,
              color: accent,
              size: 21,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'المسار المختار',
                  style: TextStyle(
                    color: accent,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  branch.title,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: LegalTheme.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (description.isNotEmpty) ...[
                  const SizedBox(height: 7),
                  Text(
                    description,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: LegalTheme.textSecondary,
                      fontSize: 13,
                      height: 1.65,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A clear, single-column card for each legal procedure.
class _StepTile extends StatelessWidget {
  final int index;
  final String text;
  final Color accent;

  const _StepTile({
    required this.index,
    required this.text,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final number = index.toString().padLeft(2, '0');
    final isLight = AppThemeController.isLight.value;

    return Container(
      key: ValueKey('step-tile-$index'),
      margin: const EdgeInsets.only(bottom: 11),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: LegalTheme.surface,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isLight ? 0.04 : 0.12),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            key: ValueKey('step-number-$index'),
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: isLight ? 0.11 : 0.18),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              number,
              style: TextStyle(
                color: accent,
                fontSize: 13,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'إجراء $number',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: accent,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  text,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontSize: 15.5,
                    height: 1.75,
                    fontWeight: FontWeight.w600,
                    color: LegalTheme.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The white card used for every section: a coloured icon, a title, a rule,
/// then the content. Public so the branch screen reuses it and the two pages
/// cannot drift apart.
class DetailSection extends StatelessWidget {
  final String title;
  final String? trailing;
  final IconData icon;
  final Color accent;
  final Widget child;

  const DetailSection({
    super.key,
    required this.title,
    required this.icon,
    required this.accent,
    this.trailing,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
      decoration: LegalTheme.card(accent),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (trailing != null) ...[
                Text(
                  trailing!,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: LegalTheme.textMuted,
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Text(
                title,
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: LegalTheme.textPrimary,
                ),
              ),
              const SizedBox(width: 10),
              Icon(icon, color: accent, size: 22),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Divider(height: 1, thickness: 1, color: LegalTheme.hairline),
          ),
          const SizedBox(height: 18),
          child,
        ],
      ),
    );
  }
}

/// Branch picker, laid out RTL so the first branch sits on the right.
class _BranchSelector extends StatelessWidget {
  final List<StepBranch> branches;
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  const _BranchSelector({
    required this.branches,
    required this.selectedIndex,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 42,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        // reverse: true places index 0 on the right in an RTL context.
        reverse: true,
        itemCount: branches.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final branch = branches[index];
          final accent = LegalTheme.branchColor(branch.title);
          final isSelected = index == selectedIndex;

          return Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => onSelect(index),
              borderRadius: BorderRadius.circular(22),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isSelected ? accent : LegalTheme.surfaceRaised,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: isSelected ? accent : accent.withValues(alpha: 0.3),
                  ),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: accent.withValues(alpha: 0.24),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isSelected) ...[
                      const Icon(
                        Icons.check_rounded,
                        size: 15,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 5),
                    ],
                    Text(
                      branch.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isSelected
                            ? Colors.white
                            : LegalTheme.textPrimary,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
