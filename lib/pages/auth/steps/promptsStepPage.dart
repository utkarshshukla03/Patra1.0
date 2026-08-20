import 'package:flutter/material.dart';

class PromptsStepPage extends StatefulWidget {
  final Function(List<Map<String, String>>) onNext;
  final VoidCallback onBack;

  const PromptsStepPage({
    Key? key,
    required this.onNext,
    required this.onBack,
  }) : super(key: key);

  @override
  State<PromptsStepPage> createState() => _PromptsStepPageState();
}

class _PromptsStepPageState extends State<PromptsStepPage>
    with TickerProviderStateMixin {
  
  bool _isValid = false;

  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  final List<String> _selectedPrompts = [
    'I won\'t shut up about...',
    'First round is on me if...',
    'A life goal of mine is...',
  ];

  final List<TextEditingController> _answerControllers = [
    TextEditingController(),
    TextEditingController(),
    TextEditingController(),
  ];

  final List<String> _promptQuestions = [
    'I won\'t shut up about...',
    'First round is on me if...',
    'A life goal of mine is...',
    'We\'ll get along if...',
    'Simple things I love...',
    'Dating me is like...',
    'My absolute happiest moment...',
    'Most spontaneous thing I\'ve done...',
    'The secret to getting on my good side...',
    'I get geeky about...',
  ];

  @override
  void initState() {
    super.initState();

    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeInOut),
    );

    // Start fade in animation
    _fadeController.forward();

    for (var controller in _answerControllers) {
      controller.addListener(_validateInput);
    }
  }

  @override
  void dispose() {
    for (var controller in _answerControllers) {
      controller.removeListener(_validateInput);
      controller.dispose();
    }
    _fadeController.dispose();
    super.dispose();
  }

  void _validateInput() {
    bool anyValid = false;
    for (var controller in _answerControllers) {
      final text = controller.text.trim();
      if (text.isNotEmpty && text.length >= 3) {
        anyValid = true;
      }
    }
    setState(() {
      _isValid = anyValid;
    });
  }

  void _showPromptPicker(int indexToUpdate) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(30),
            topRight: Radius.circular(30),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Select a Prompt',
              style: TextStyle(
                fontFamily: 'Ginger',
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1A1A1A),
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _promptQuestions.length,
                itemBuilder: (context, index) {
                  final prompt = _promptQuestions[index];
                  final isSelected = prompt == _selectedPrompts[indexToUpdate];
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    title: Text(
                      prompt,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                        color: isSelected ? const Color(0xFFB5735A) : Colors.grey[800],
                      ),
                    ),
                    trailing: isSelected
                        ? const Icon(Icons.check_circle, color: Color(0xFFB5735A))
                        : null,
                    onTap: () {
                      setState(() {
                        _selectedPrompts[indexToUpdate] = prompt;
                      });
                      Navigator.pop(context);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _proceedToNext() {
    final List<Map<String, String>> promptList = [];
    for (int i = 0; i < 3; i++) {
      final answer = _answerControllers[i].text.trim();
      if (answer.isNotEmpty) {
        promptList.add({
          'question': _selectedPrompts[i],
          'answer': answer,
        });
      }
    }
    widget.onNext(promptList);
  }

  Widget _buildPromptSection(int index) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'PROMPT SECTION ${index + 1}',
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.5,
            color: Color(0xFF8A6AB8),
          ),
        ),
        const SizedBox(height: 8),
        
        // Prompt Selector
        GestureDetector(
          onTap: () => _showPromptPicker(index),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFF3EFE9),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: const Color(0xFFE5DFD5), width: 1),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.chat_bubble_outline_rounded,
                  color: Color(0xFFB5735A),
                  size: 20,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _selectedPrompts[index],
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1A1A1A),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: Colors.grey[600],
                  size: 22,
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 8),

        // Shorter height textfield
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFFF3EFE9), // Light Warm Grey/Cream
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: const Color(0xFFE5DFD5), width: 1),
          ),
          child: TextField(
            controller: _answerControllers[index],
            maxLines: 2, // Shorter height maxLines
            maxLength: 150,
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[800],
              fontWeight: FontWeight.w500,
              height: 1.2,
            ),
            decoration: InputDecoration(
              border: InputBorder.none,
              hintText: 'Type your answer here...',
              hintStyle: TextStyle(
                color: Colors.grey[500],
                fontSize: 14,
              ),
              prefixIcon: const Icon(
                Icons.edit_note_rounded,
                color: Color(0xFFB5735A), // Terracotta
                size: 20,
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 10, // Shorter height padding
              ),
              counterStyle: TextStyle(
                color: Colors.grey[500],
                fontSize: 11,
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isKeyboardOpen = MediaQuery.of(context).viewInsets.bottom > 0;
    return FadeTransition(
      opacity: _fadeAnimation,
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: constraints.maxHeight,
              ),
              child: IntrinsicHeight(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 25.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(height: isKeyboardOpen ? 10 : 20),

                      // Back button
                      GestureDetector(
                        onTap: widget.onBack,
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          child: Icon(
                            Icons.arrow_back_ios,
                            color: Colors.grey[600],
                            size: 24,
                          ),
                        ),
                      ),

                      SizedBox(height: isKeyboardOpen ? 10 : 20),

                      // Heading
                      Text(
                        'Choose Prompts',
                        style: TextStyle(
                          fontSize: isKeyboardOpen ? 24 : 32,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey[800],
                          height: 1.3,
                        ),
                      ),

                      const SizedBox(height: 8),

                      Text(
                        'Answer up to 3 prompts to express yourself beyond photos!',
                        style: TextStyle(
                          fontSize: 15,
                          color: Colors.grey[600],
                          height: 1.4,
                        ),
                      ),

                      SizedBox(height: isKeyboardOpen ? 15 : 25),

                      // List of Prompt Sections
                      ...List.generate(3, (index) => _buildPromptSection(index)),

                      const Spacer(),

                      SizedBox(height: isKeyboardOpen ? 10 : 20),

                      // Navigation Row
                      Row(
                        children: [
                          // Skip Prompt Button
                          Expanded(
                            flex: 1,
                            child: GestureDetector(
                              onTap: () {
                                widget.onNext([]); // Skip with empty list
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 16),
                                decoration: BoxDecoration(
                                  border: Border.all(color: Colors.grey.withOpacity(0.3)),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Center(
                                  child: Text(
                                    'Skip',
                                    style: TextStyle(
                                      color: Colors.grey[600],
                                      fontSize: 16,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(width: 15),

                          // Next Button
                          Expanded(
                            flex: 2,
                            child: GestureDetector(
                              onTap: _isValid ? _proceedToNext : null,
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 16),
                                decoration: BoxDecoration(
                                  color: _isValid
                                      ? const Color(0xFFB5735A)
                                      : Colors.grey[300],
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Center(
                                  child: Text(
                                    'Next',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),

                      SizedBox(height: isKeyboardOpen ? 10 : 30),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
