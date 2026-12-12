import 'package:flutter/material.dart';

import '../../../theme/theme.dart';
import '../../../utils/profile_utils.dart';
import 'signup_widgets.dart';

class DobStepPage extends StatefulWidget {
  final ValueChanged<DateTime> onNext;
  final VoidCallback onBack;

  /// Today, for tests. Defaults to [DateTime.now].
  final DateTime Function()? clock;

  const DobStepPage({
    super.key,
    required this.onNext,
    required this.onBack,
    this.clock,
  });

  /// Whole years between [birthDate] and [today].
  static int ageOn(DateTime birthDate, DateTime today) {
    var age = today.year - birthDate.year;
    if (today.month < birthDate.month ||
        (today.month == birthDate.month && today.day < birthDate.day)) {
      age--;
    }
    return age;
  }

  @override
  State<DobStepPage> createState() => _DobStepPageState();
}

class _DobStepPageState extends State<DobStepPage> {
  DateTime? _selected;

  DateTime get _today => (widget.clock ?? DateTime.now)();

  Future<void> _pickDate() async {
    final today = _today;
    // Must be 18+: anyone born on or before this exact date today.
    final latest =
        DateTime(today.year - ProfileUtils.minimumAge, today.month, today.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _selected ?? latest,
      firstDate: DateTime(today.year - 100),
      lastDate: latest,
      // Start on the year grid: scrolling back month by month is slow.
      initialDatePickerMode:
          _selected == null ? DatePickerMode.year : DatePickerMode.day,
      helpText: 'Your date of birth',
      confirmText: 'Done',
    );
    if (picked != null && mounted) setState(() => _selected = picked);
  }

  String _format(DateTime date) {
    return MaterialLocalizations.of(context).formatMediumDate(date);
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    final age = selected == null ? null : DobStepPage.ageOn(selected, _today);
    final canContinue = age != null && age >= ProfileUtils.minimumAge;
    final colors = context.colors;

    return SignupStepBody(
      actions: SignupActions(
        primary: SignupPrimaryButton(
          label: 'Continue',
          onPressed: canContinue ? () => widget.onNext(selected!) : null,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SignupBackButton(onPressed: widget.onBack),
          const SizedBox(height: AppSpacing.sm),
          const SignupHeading(
            title: 'When\'s your birthday?',
            subtitle: 'Your age is shown on your profile. Your birthday '
                'stays private.',
          ),
          const SizedBox(height: AppSpacing.xl),
          Semantics(
            button: true,
            label: selected == null
                ? 'Choose your date of birth'
                : 'Date of birth, ${_format(selected)}, age $age. '
                    'Tap to change',
            excludeSemantics: true,
            child: Material(
              color: selected == null
                  ? colors.surfaceContainerLow
                  : colors.primaryContainer,
              shape: RoundedRectangleBorder(
                borderRadius: AppRadius.mdAll,
                side: BorderSide(
                  color:
                      selected == null ? colors.outlineVariant : colors.primary,
                  width: selected == null ? 1 : 2,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: _pickDate,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Row(
                    children: [
                      Icon(
                        Icons.cake_outlined,
                        color: selected == null
                            ? context.patra.textSecondary
                            : colors.primary,
                      ),
                      const SizedBox(width: AppSpacing.lg),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              selected == null
                                  ? 'Choose your date of birth'
                                  : _format(selected),
                              style: context.text.titleMedium?.copyWith(
                                color: selected == null
                                    ? context.patra.textSecondary
                                    : null,
                              ),
                            ),
                            if (age != null) ...[
                              const SizedBox(height: AppSpacing.xxs),
                              Text(
                                'You\'re $age',
                                style: context.text.bodyMedium?.copyWith(
                                    color: context.patra.textSecondary),
                              ),
                            ],
                          ],
                        ),
                      ),
                      Icon(Icons.edit_calendar_outlined,
                          color: context.patra.textTertiary),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          const SignupNote(
            text: 'You must be ${ProfileUtils.minimumAge} or older to use '
                'Patra.',
          ),
        ],
      ),
    );
  }
}
