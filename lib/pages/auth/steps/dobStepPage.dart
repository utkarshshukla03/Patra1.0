import 'package:flutter/material.dart';
import 'signup_widgets.dart';

class DobStepPage extends StatefulWidget {
  final Function(DateTime) onNext;
  final VoidCallback onBack;

  const DobStepPage({
    Key? key,
    required this.onNext,
    required this.onBack,
  }) : super(key: key);

  @override
  State<DobStepPage> createState() => _DobStepPageState();
}

class _DobStepPageState extends State<DobStepPage> {
  DateTime? selectedDate;
  final TextEditingController _dobController = TextEditingController();

  @override
  void dispose() {
    _dobController.dispose();
    super.dispose();
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime currentDate = DateTime.now();
    final DateTime minDate = DateTime(currentDate.year - 100); // 100 years ago
    // Must be 18+: anyone born on or before this exact date today.
    final DateTime maxDate =
        DateTime(currentDate.year - 18, currentDate.month, currentDate.day);

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: selectedDate ?? maxDate,
      firstDate: minDate,
      lastDate: maxDate,
      helpText: 'Select your date of birth',
      cancelText: 'Cancel',
      confirmText: 'Select',
      builder: (BuildContext context, Widget? child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: Colors.pink,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: Colors.black,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null && picked != selectedDate) {
      setState(() {
        selectedDate = picked;
        _dobController.text =
            "${picked.day.toString().padLeft(2, '0')}/${picked.month.toString().padLeft(2, '0')}/${picked.year}";
      });
    }
  }

  int _calculateAge(DateTime birthDate) {
    final DateTime today = DateTime.now();
    int age = today.year - birthDate.year;
    if (today.month < birthDate.month ||
        (today.month == birthDate.month && today.day < birthDate.day)) {
      age--;
    }
    return age;
  }

  @override
  Widget build(BuildContext context) {
    final age = selectedDate != null ? _calculateAge(selectedDate!) : null;
    return SignupStepBody(
      actions: SignupActions(
        primary: SignupPrimaryButton(
          label: 'Continue',
          onPressed: age != null && age >= 18
              ? () => widget.onNext(selectedDate!)
              : null,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SignupBackButton(onPressed: widget.onBack),
          const SizedBox(height: 16),
          const SignupHeading(
            title: 'When\'s your birthday?',
            subtitle:
                'Your age is shown on your profile. Your birthday stays private.',
          ),
          const SizedBox(height: 32),

          // Date input
          Semantics(
            button: true,
            label: selectedDate != null
                ? 'Date of birth, ${_dobController.text}. Tap to change'
                : 'Select your date of birth',
            child: GestureDetector(
              onTap: () => _selectDate(context),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.grey[50],
                  border: Border.all(
                    color:
                        selectedDate != null ? Colors.pink : Colors.grey[300]!,
                    width: 2,
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: ExcludeSemantics(
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: selectedDate != null
                              ? Colors.pink
                              : Colors.grey[400],
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.cake,
                            color: Colors.white, size: 24),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              selectedDate != null
                                  ? _dobController.text
                                  : 'Tap to select date',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                color: selectedDate != null
                                    ? Colors.black
                                    : Colors.grey[500],
                              ),
                            ),
                            if (age != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Age: $age years',
                                style: TextStyle(
                                    fontSize: 14, color: Colors.grey[600]),
                              ),
                            ],
                          ],
                        ),
                      ),
                      Icon(Icons.calendar_today,
                          color: Colors.grey[400], size: 20),
                    ],
                  ),
                ),
              ),
            ),
          ),

          const SizedBox(height: 20),
          Row(
            children: [
              Icon(Icons.info_outline, color: Colors.grey[600], size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'You must be 18 or older to use Patra.',
                  style: TextStyle(color: Colors.grey[600], fontSize: 14),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
