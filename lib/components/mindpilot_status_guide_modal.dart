import 'dart:ui';

import 'package:mindpilot/export.dart';

class _GuideSlide {
  final String badge;
  final String title;
  final String summary;
  final IconData icon;
  final Color accentColor;
  final String proTip;

  const _GuideSlide({
    required this.badge,
    required this.title,
    required this.summary,
    required this.icon,
    required this.accentColor,
    required this.proTip,
  });
}

/// A social-media-style status/story viewer with 6 automated slides
/// explaining how to use MindPilot's core features effectively.
class MindPilotStatusGuideModal extends StatefulWidget {
  const MindPilotStatusGuideModal({super.key});

  static Future<void> show(BuildContext context) {
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'MindPilot Guide',
      barrierColor: Colors.black.withValues(alpha: 0.85),
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (context, animation, secondaryAnimation) {
        return const MindPilotStatusGuideModal();
      },
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  @override
  State<MindPilotStatusGuideModal> createState() =>
      _MindPilotStatusGuideModalState();
}

class _MindPilotStatusGuideModalState extends State<MindPilotStatusGuideModal>
    with SingleTickerProviderStateMixin {
  static const Duration _slideDuration = Duration(seconds: 8);

  late final AnimationController _progressController;
  int _currentIndex = 0;
  bool _isPaused = false;
  bool _isClosing = false;

  static const List<_GuideSlide> _slides = [
    _GuideSlide(
      badge: '1 OF 7 • ASK AI',
      title: 'How to Use the Ask Section',
      summary:
          'Tap the glowing ASK button at the bottom-right corner or "Ask AI" on Home to chat with MindPilot about decisions, study topics, or scripture. You can also tap the speaker icon on any reply to listen hands-free, or check in with your Daily Mood on Home for tailored verses and focus tasks.',
      icon: Icons.auto_awesome,
      accentColor: Color(0xFF8B5CF6),
      proTip:
          'Include your goal or context (e.g., "Explain Romans 8 simply") for sharper, actionable answers.',
    ),
    _GuideSlide(
      badge: '2 OF 7 • BIBLE QUIZ',
      title: 'How to Use the Bible Quiz',
      summary:
          'Open the Bible tab in the bottom bar and switch to Bible Quiz. Choose General Bible Knowledge, Specific Chapter Study, or Deep Learning & Application, then answer multiple-choice questions with instant verse explanations—or invite friends into a Group Quiz via QR code.',
      icon: Icons.quiz_outlined,
      accentColor: Color(0xFFF59E0B),
      proTip:
          'Read a chapter in Read & Learn first—MindPilot remembers your last read chapter so you can quiz on it right away.',
    ),
    _GuideSlide(
      badge: '3 OF 7 • PERSONAL LEARNING',
      title: 'General Quiz for Personal Learning',
      summary:
          'Inside Bible Quiz, tap Select Quiz Category to explore Technology & Coding, Science & Physics, English & Literature, Economics & Finance, or Personality & Mindfulness. You can also pick Custom Topic to test yourself on any subject and review AI explanations to earn XP.',
      icon: Icons.school_outlined,
      accentColor: Color(0xFF10B981),
      proTip:
          'Use Custom Topic before exams or interviews to drill weak areas in quick 5-minute bursts.',
    ),
    _GuideSlide(
      badge: '4 OF 7 • CHAPTER SUMMARY',
      title: 'Summarise Any Bible Chapter You Read',
      summary:
          'In the Bible tab under Read & Learn, select your Translation, Book, and Chapter to read the passage. Scroll below the verses and tap Explanation to generate an AI summary with key themes, then tap Read Explanation to listen while you reflect.',
      icon: Icons.menu_book_outlined,
      accentColor: Color(0xFF3B82F6),
      proTip:
          'Pair Explanation with Specific Chapter Study in the quiz tab to lock in what you just read.',
    ),
    _GuideSlide(
      badge: '5 OF 7 • FOCUS TIMER',
      title: 'How to Use the Focus Timer',
      summary:
          'Tap Focus in the bottom bar, pick your session duration, and choose a completion Sound or Ambient Music. You can toggle Join Silent Study Lounge to study alongside others, enable Airplane mode when prompted, and track your completed sessions in Focus History.',
      icon: Icons.timer_outlined,
      accentColor: Color(0xFFEC4899),
      proTip:
          'Schedule tasks from Home and launch Focus directly from a task so your timer and to-do list stay synced.',
    ),
    _GuideSlide(
      badge: '6 OF 7 • RIDDLES & JOKES',
      title: 'How to Use Riddles & Jokes',
      summary:
          'Open the Bible tab and swipe to Riddles & Jokes. Switch between Riddle and Joke mode across Bible, Logic, Tech, or General categories, submit guesses or reveal punchlines, and tap Play to hear them read aloud.',
      icon: Icons.sentiment_very_satisfied_outlined,
      accentColor: Color(0xFF06B6D4),
      proTip:
          'Use Riddles & Jokes as a quick 2-minute mental reset between Focus sessions or quizzes.',
    ),
    _GuideSlide(
      badge: '7 OF 7 • AI INTERVIEW RECRUITER',
      title: 'Practice for Job Interviews with AI Recruiter (Any Profession)',
      summary:
          'You can practice for your interview before the D-Day, with AI recruiter. Just Tap AI Interview Recruiter on the Home screen, choose a preset career field or select "Other (type below)" to enter any profession, and pick your seniority level. Answer realistic recruiter questions by voice or text to receive an overall score and tailored feedback.',
      icon: Icons.mic_external_on_outlined,
      accentColor: Color(0xFFF97316),
      proTip:
          'Try Senior/Lead level on your custom profession to practice tough behavioral and scenario questions.',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _progressController =
        AnimationController(vsync: this, duration: _slideDuration)
          ..addStatusListener((status) {
            if (status == AnimationStatus.completed) {
              _nextSlide();
            }
          });
    _progressController.forward();
  }

  @override
  void dispose() {
    _progressController.dispose();
    super.dispose();
  }

  void _closeModal() {
    if (_isClosing || !mounted) return;
    _isClosing = true;
    _progressController.stop();
    Navigator.of(context).pop();
  }

  void _nextSlide() {
    if (!mounted || _isClosing) return;
    if (_currentIndex < _slides.length - 1) {
      setState(() {
        _currentIndex++;
        _isPaused = false;
      });
      _progressController.forward(from: 0.0);
    } else {
      _closeModal();
    }
  }

  void _previousSlide() {
    if (!mounted || _isClosing) return;
    if (_progressController.value > 0.15 && _currentIndex > 0) {
      setState(() {
        _currentIndex--;
        _isPaused = false;
      });
      _progressController.forward(from: 0.0);
    } else if (_currentIndex > 0) {
      setState(() {
        _currentIndex--;
        _isPaused = false;
      });
      _progressController.forward(from: 0.0);
    } else {
      setState(() => _isPaused = false);
      _progressController.forward(from: 0.0);
    }
  }

  void _togglePause() {
    if (!mounted) return;
    setState(() {
      _isPaused = !_isPaused;
      if (_isPaused) {
        _progressController.stop();
      } else {
        _progressController.forward();
      }
    });
  }

  void _pauseOnHold() {
    if (!mounted || _isPaused) return;
    setState(() {
      _isPaused = true;
      _progressController.stop();
    });
  }

  void _resumeAfterHold() {
    if (!mounted || !_isPaused) return;
    setState(() {
      _isPaused = false;
      _progressController.forward();
    });
  }

  void _handleTapUp(TapUpDetails details, double width) {
    final dx = details.localPosition.dx;
    if (dx < width * 0.3) {
      _previousSlide();
    } else {
      _nextSlide();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<AppTheme>();
    final slide = _slides[_currentIndex];

    return Material(
      color: Colors.transparent,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(26),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      const Color(0xFF141724),
                      slide.accentColor.withValues(alpha: 0.16),
                      const Color(0xFF0B0D14),
                    ],
                  ),
                  border: Border.all(
                    color: slide.accentColor.withValues(alpha: 0.45),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: slide.accentColor.withValues(alpha: 0.22),
                      blurRadius: 30,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onLongPressStart: (_) => _pauseOnHold(),
                      onLongPressEnd: (_) => _resumeAfterHold(),
                      onTapUp: (details) =>
                          _handleTapUp(details, constraints.maxWidth),
                      child: Column(
                        children: [
                          // Top progress bars & header
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                            child: Column(
                              children: [
                                _buildSegmentedProgressBar(slide),
                                const SizedBox(height: 14),
                                _buildHeader(theme, slide),
                              ],
                            ),
                          ),
                          // Slide body
                          Expanded(
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 240),
                              transitionBuilder: (child, anim) =>
                                  FadeTransition(opacity: anim, child: child),
                              child: SingleChildScrollView(
                                key: ValueKey<int>(_currentIndex),
                                padding: const EdgeInsets.fromLTRB(
                                  20,
                                  8,
                                  20,
                                  16,
                                ),
                                child: _buildSlideContent(theme, slide),
                              ),
                            ),
                          ),
                          // Bottom navigation controls
                          _buildFooter(theme, slide),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSegmentedProgressBar(_GuideSlide slide) {
    return AnimatedBuilder(
      animation: _progressController,
      builder: (context, _) {
        return Row(
          children: List.generate(_slides.length, (index) {
            double value;
            if (index < _currentIndex) {
              value = 1.0;
            } else if (index == _currentIndex) {
              value = _progressController.value;
            } else {
              value = 0.0;
            }
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  right: index == _slides.length - 1 ? 0 : 5,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: value.clamp(0.0, 1.0),
                    minHeight: 3.5,
                    backgroundColor: Colors.white.withValues(alpha: 0.2),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      index == _currentIndex ? slide.accentColor : Colors.white,
                    ),
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }

  Widget _buildHeader(AppTheme theme, _GuideSlide slide) {
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: slide.accentColor.withValues(alpha: 0.22),
            border: Border.all(color: slide.accentColor.withValues(alpha: 0.6)),
          ),
          child: Icon(slide.icon, color: slide.accentColor, size: 18),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PrimaryText(
                text: 'MindPilot Guide',
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
              SecondaryText(
                text: _isPaused
                    ? 'Paused • Hold or tap to resume'
                    : 'Tap left/right • Hold to pause',
                fontSize: 10,
                color: Colors.white.withValues(alpha: 0.6),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: _togglePause,
          tooltip: _isPaused ? 'Play' : 'Pause',
          icon: Icon(
            _isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
            color: Colors.white.withValues(alpha: 0.9),
            size: 22,
          ),
        ),
        IconButton(
          onPressed: _closeModal,
          tooltip: 'Close',
          icon: Icon(
            Icons.close_rounded,
            color: Colors.white.withValues(alpha: 0.9),
            size: 22,
          ),
        ),
      ],
    );
  }

  Widget _buildSlideContent(AppTheme theme, _GuideSlide slide) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Badge + Hero Icon
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: slide.accentColor.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: slide.accentColor.withValues(alpha: 0.45),
                ),
              ),
              child: SecondaryText(
                text: slide.badge,
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: slide.accentColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Center(
          child: Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  slide.accentColor.withValues(alpha: 0.35),
                  slide.accentColor.withValues(alpha: 0.1),
                ],
              ),
              border: Border.all(
                color: slide.accentColor.withValues(alpha: 0.55),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: slide.accentColor.withValues(alpha: 0.25),
                  blurRadius: 20,
                ),
              ],
            ),
            child: Icon(slide.icon, color: slide.accentColor, size: 34),
          ),
        ),
        const SizedBox(height: 18),
        PrimaryText(
          text: slide.title,
          fontSize: 22,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
          ),
          child: SecondaryText(
            text: slide.summary,
            fontSize: 14,
            color: Colors.white.withValues(alpha: 0.92),
          ),
        ),
        const SizedBox(height: 14),
        // Pro tip callout
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: slide.accentColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: slide.accentColor.withValues(alpha: 0.35),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.lightbulb_outline, color: slide.accentColor, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    PrimaryText(
                      text: 'Pro Tip',
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: slide.accentColor,
                    ),
                    const SizedBox(height: 2),
                    SecondaryText(
                      text: slide.proTip,
                      fontSize: 12,
                      color: Colors.white.withValues(alpha: 0.88),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFooter(AppTheme theme, _GuideSlide slide) {
    final isLast = _currentIndex == _slides.length - 1;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
      ),
      child: Row(
        children: [
          if (_currentIndex > 0)
            TextButton.icon(
              onPressed: _previousSlide,
              icon: const Icon(
                Icons.arrow_back_ios_new,
                size: 14,
                color: Colors.white70,
              ),
              label: const SecondaryText(
                text: 'Prev',
                fontSize: 12,
                color: Colors.white70,
              ),
            )
          else
            const SizedBox(width: 72),
          const Spacer(),
          Row(
            children: List.generate(_slides.length, (i) {
              final active = i == _currentIndex;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: active ? 16 : 6,
                height: 6,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3),
                  color: active
                      ? slide.accentColor
                      : Colors.white.withValues(alpha: 0.25),
                ),
              );
            }),
          ),
          const Spacer(),
          ElevatedButton(
            onPressed: _nextSlide,
            style: ElevatedButton.styleFrom(
              backgroundColor: slide.accentColor,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              elevation: 0,
            ),
            child: PrimaryText(
              text: isLast ? 'Got it' : 'Next',
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Colors.black,
            ),
          ),
        ],
      ),
    );
  }
}
