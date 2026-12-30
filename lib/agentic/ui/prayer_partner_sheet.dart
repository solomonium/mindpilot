import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:mindpilot/export.dart';
import '../prayer_partner_service.dart';

enum _PrayerStage { offer, generating, praying }

/// Non-blocking bottom sheet for MindPilot's Voice & Agentic Prayer Partner.
class PrayerPartnerSheet extends StatefulWidget {
  final String userName;
  final String? calendarSummary;
  final bool speakPromptOnOpen;
  final bool autoStartImmediately;
  final String? alarmPeriod;

  const PrayerPartnerSheet({
    super.key,
    required this.userName,
    this.calendarSummary,
    this.speakPromptOnOpen = true,
    this.autoStartImmediately = false,
    this.alarmPeriod,
  });

  static Future<void> show(
    BuildContext context, {
    required String userName,
    String? calendarSummary,
    bool speakPromptOnOpen = true,
    bool autoStartImmediately = false,
    String? alarmPeriod,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PrayerPartnerSheet(
        userName: userName,
        calendarSummary: calendarSummary,
        speakPromptOnOpen: speakPromptOnOpen,
        autoStartImmediately: autoStartImmediately,
        alarmPeriod: alarmPeriod,
      ),
    );
  }

  @override
  State<PrayerPartnerSheet> createState() => _PrayerPartnerSheetState();
}

class _PrayerPartnerSheetState extends State<PrayerPartnerSheet> {
  final FlutterTts _tts = FlutterTts();
  final stt.SpeechToText _speech = stt.SpeechToText();
  final TextEditingController _intentController = TextEditingController();

  _PrayerStage _stage = _PrayerStage.offer;
  bool _isSpeaking = false;
  bool _isListening = false;
  bool _savedToJournal = false;
  bool _isSaving = false;
  String? _activeTopic;
  String _prayerText = '';

  static const List<String> _quickTopics = [
    'Peace & Calm',
    'Focus & Clarity',
    'Gratitude',
    'Strength Today',
  ];

  @override
  void initState() {
    super.initState();
    _setupTts();
    if (widget.autoStartImmediately) {
      _stage = _PrayerStage.generating;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _startAlarmPrayerSequence();
      });
    } else if (widget.speakPromptOnOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _speakOfferPrompt();
      });
    }
  }

  /// Speaks the time-of-day greeting + "It's time for morning/night prayer." immediately
  /// while generating a fresh AI prayer in parallel, then reads the prayer right away.
  Future<void> _startAlarmPrayerSequence() async {
    if (_isListening) {
      await _speech.stop();
    }

    final firstName = widget.userName.trim().isEmpty
        ? 'Friend'
        : widget.userName.trim().split(' ').first;
    final isMorning = widget.alarmPeriod == 'morning' ||
        (widget.alarmPeriod == null && DateTime.now().hour < 12);
    final greeting = isMorning ? 'Good morning' : 'Good evening';
    final announcement = isMorning
        ? "$greeting, $firstName. It's time for morning prayer."
        : "$greeting, $firstName. It's time for night prayer.";

    // Start generating the fresh prayer immediately in the background
    final prayerFuture = PrayerPartnerService().generatePrayer(
      userName: widget.userName,
      calendarSummary: widget.calendarSummary,
      includeGreeting: false,
      periodOverride: widget.alarmPeriod,
      context: mounted ? context : null,
    );

    // Immediately speak the greeting & prayer announcement
    try {
      await _tts.stop();
      await _tts.setLanguage('en-US');
      await _tts.setSpeechRate(0.47);
      await _tts.setPitch(0.98);
      await _tts.awaitSpeakCompletion(true);
      if (mounted) setState(() => _isSpeaking = true);
      await _tts.speak(announcement);
    } catch (e) {
      safePrint('Prayer alarm announcement TTS error: $e');
    } finally {
      if (mounted) setState(() => _isSpeaking = false);
    }

    final generated = await prayerFuture;
    if (!mounted) return;

    setState(() {
      _prayerText = generated;
      _stage = _PrayerStage.praying;
      _savedToJournal = false;
    });

    await _speakPrayer(generated);
  }

  void _setupTts() {
    _tts.setCompletionHandler(() {
      if (mounted) {
        setState(() => _isSpeaking = false);
      }
    });
    _tts.setCancelHandler(() {
      if (mounted) {
        setState(() => _isSpeaking = false);
      }
    });
  }

  Future<void> _speakOfferPrompt() async {
    try {
      await _tts.stop();
      await _tts.setLanguage('en-US');
      await _tts.setSpeechRate(0.48);
      if (mounted) setState(() => _isSpeaking = true);
      await _tts.speak(
        'Would you like to share a short prayer to center your day?',
      );
    } catch (e) {
      safePrint('Prayer offer TTS error: $e');
      if (mounted) setState(() => _isSpeaking = false);
    }
  }

  Future<void> _toggleListening() async {
    if (_isListening) {
      await _speech.stop();
      if (mounted) setState(() => _isListening = false);
      return;
    }

    try {
      await _tts.stop();
      final available = await _speech.initialize(
        onStatus: (status) {
          if ((status == 'done' || status == 'notListening') && mounted) {
            setState(() => _isListening = false);
          }
        },
        onError: (error) {
          safePrint('Prayer STT error: $error');
          if (mounted) setState(() => _isListening = false);
        },
      );

      if (!available) {
        if (mounted) {
          context.showInAppNotification(
            'Microphone is unavailable on this device.',
            type: InAppNotificationType.error,
          );
        }
        return;
      }

      if (mounted) setState(() => _isListening = true);
      await _speech.listen(
        listenOptions: stt.SpeechListenOptions(
          listenFor: const Duration(seconds: 12),
          pauseFor: const Duration(seconds: 3),
        ),
        onResult: (result) {
          if (!mounted) return;
          setState(() {
            _intentController.text = result.recognizedWords;
          });
          if (result.finalResult && result.recognizedWords.trim().isNotEmpty) {
            setState(() => _isListening = false);
            _startPrayer(intent: result.recognizedWords.trim());
          }
        },
      );
    } catch (e) {
      safePrint('Prayer STT start error: $e');
      if (mounted) setState(() => _isListening = false);
    }
  }

  Future<void> _startPrayer({
    String? intent,
    bool includeGreeting = false,
  }) async {
    if (_isListening) {
      await _speech.stop();
    }
    await _tts.stop();

    final trimmedIntent = intent?.trim();
    setState(() {
      _stage = _PrayerStage.generating;
      _activeTopic = (trimmedIntent != null && trimmedIntent.isNotEmpty)
          ? trimmedIntent
          : null;
      _savedToJournal = false;
    });

    final generated = await PrayerPartnerService().generatePrayer(
      userName: widget.userName,
      intent: trimmedIntent,
      calendarSummary: widget.calendarSummary,
      includeGreeting: includeGreeting,
      periodOverride: widget.alarmPeriod,
      context: mounted ? context : null,
    );

    if (!mounted) return;
    setState(() {
      _prayerText = generated;
      _stage = _PrayerStage.praying;
    });

    await _speakPrayer(generated);
  }

  Future<void> _speakPrayer(String text) async {
    try {
      await _tts.stop();
      await _tts.setLanguage('en-US');
      await _tts.setSpeechRate(0.45);
      await _tts.setPitch(0.98);
      if (mounted) setState(() => _isSpeaking = true);
      await _tts.speak(text);
    } catch (e) {
      safePrint('Prayer playback TTS error: $e');
      if (mounted) setState(() => _isSpeaking = false);
    }
  }

  Future<void> _togglePlayback() async {
    if (_isSpeaking) {
      await _tts.stop();
      if (mounted) setState(() => _isSpeaking = false);
    } else if (_prayerText.isNotEmpty) {
      await _speakPrayer(_prayerText);
    }
  }

  Future<void> _saveToJournal() async {
    if (_isSaving || _savedToJournal || _prayerText.isEmpty) return;
    setState(() => _isSaving = true);

    final ok = await PrayerPartnerService().savePrayerToJournal(
      prayerText: _prayerText,
      topic: _activeTopic,
      context: mounted ? context : null,
    );

    if (!mounted) return;
    setState(() {
      _isSaving = false;
      _savedToJournal = ok;
    });

    context.showInAppNotification(
      ok ? 'Prayer saved to your Journal.' : 'Could not save prayer right now.',
      type: ok ? InAppNotificationType.success : InAppNotificationType.error,
    );
  }

  @override
  void dispose() {
    _tts.stop();
    _speech.stop();
    _intentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppTheme theme = context.watch();
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        decoration: BoxDecoration(
          color: theme.brandDark,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(
            color: theme.primaryBase.withValues(alpha: 0.25),
            width: 1,
          ),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.accentTxt.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              16.verticalSpace,
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: theme.primaryBase.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.volunteer_activism_outlined,
                      color: theme.primaryBase,
                      size: 22,
                    ),
                  ),
                  12.horizontalSpace,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        PrimaryText(
                          text: 'Prayer Partner',
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: theme.accentTxt,
                        ),
                        SecondaryText(
                          text: _stage == _PrayerStage.praying
                              ? (_isSpeaking
                                    ? 'Speaking calmly...'
                                    : 'Take a quiet breath')
                              : 'A 30-second moment of peace',
                          fontSize: 12,
                          color: theme.accentTxt.withValues(alpha: 0.65),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.close,
                      color: theme.accentTxt.withValues(alpha: 0.7),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              20.verticalSpace,
              if (_stage == _PrayerStage.offer) _buildOfferBody(theme),
              if (_stage == _PrayerStage.generating) _buildGeneratingBody(theme),
              if (_stage == _PrayerStage.praying) _buildPrayingBody(theme),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOfferBody(AppTheme theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PrimaryText(
          text:
              'Would you like a short spoken prayer before you dive into your day?',
          fontSize: 15,
          color: theme.accentTxt,
        ),
        14.verticalSpace,
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _quickTopics.map((topic) {
            return ActionChip(
              backgroundColor: theme.primaryBase.withValues(alpha: 0.14),
              side: BorderSide(
                color: theme.primaryBase.withValues(alpha: 0.35),
              ),
              label: PrimaryText(
                text: topic,
                fontSize: 12,
                color: theme.accentTxt,
              ),
              onPressed: () => _startPrayer(intent: topic),
            );
          }).toList(),
        ),
        16.verticalSpace,
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _intentController,
                style: TextStyle(color: theme.accentTxt, fontSize: 14),
                decoration: InputDecoration(
                  hintText: 'Or type/speak what is on your heart...',
                  hintStyle: TextStyle(
                    color: theme.accentTxt.withValues(alpha: 0.45),
                    fontSize: 13,
                  ),
                  filled: true,
                  fillColor: theme.accentTxt.withValues(alpha: 0.06),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
                onSubmitted: (val) => _startPrayer(intent: val),
              ),
            ),
            10.horizontalSpace,
            GestureDetector(
              onTap: _toggleListening,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _isListening
                      ? Colors.redAccent
                      : theme.primaryBase.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  _isListening ? Icons.mic : Icons.mic_none,
                  color: _isListening ? Colors.white : theme.primaryBase,
                  size: 22,
                ),
              ),
            ),
          ],
        ),
        18.verticalSpace,
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  side: BorderSide(
                    color: theme.accentTxt.withValues(alpha: 0.25),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
                onPressed: () => Navigator.of(context).pop(),
                child: PrimaryText(
                  text: 'Not now',
                  fontSize: 14,
                  color: theme.accentTxt.withValues(alpha: 0.75),
                ),
              ),
            ),
            12.horizontalSpace,
            Expanded(
              flex: 2,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.primaryBase,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
                onPressed: () => _startPrayer(
                  intent: _intentController.text.trim(),
                ),
                icon: const Icon(Icons.play_arrow_rounded, color: Colors.white),
                label: const PrimaryText(
                  text: 'Yes, pray with me',
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildGeneratingBody(AppTheme theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Center(
        child: Column(
          children: [
            CircularProgressIndicator(color: theme.primaryBase),
            16.verticalSpace,
            SecondaryText(
              text: 'Preparing a quiet prayer for you...',
              fontSize: 13,
              color: theme.accentTxt.withValues(alpha: 0.75),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPrayingBody(AppTheme theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          constraints: const BoxConstraints(maxHeight: 220),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: theme.accentTxt.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: theme.primaryBase.withValues(alpha: 0.2),
            ),
          ),
          child: SingleChildScrollView(
            child: PrimaryText(
              text: _prayerText,
              fontSize: 15,
              color: theme.accentTxt,
            ),
          ),
        ),
        16.verticalSpace,
        SizedBox(
          width: double.infinity,
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.primaryBase,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: _togglePlayback,
                icon: Icon(
                  _isSpeaking ? Icons.stop_rounded : Icons.volume_up_rounded,
                  color: Colors.white,
                  size: 20,
                ),
                label: PrimaryText(
                  text: _isSpeaking ? 'Stop Voice' : 'Listen Again',
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  side: BorderSide(
                    color: _savedToJournal
                        ? Colors.green
                        : theme.accentTxt.withValues(alpha: 0.25),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: _savedToJournal || _isSaving ? null : _saveToJournal,
                icon: Icon(
                  _savedToJournal
                      ? Icons.check_circle_outline
                      : Icons.bookmark_add_outlined,
                  color: _savedToJournal ? Colors.green : theme.accentTxt,
                  size: 18,
                ),
                label: PrimaryText(
                  text: _savedToJournal
                      ? 'Saved'
                      : (_isSaving ? 'Saving...' : 'Save to Journal'),
                  fontSize: 13,
                  color: _savedToJournal ? Colors.green : theme.accentTxt,
                ),
              ),
              TextButton(
                onPressed: () {
                  _tts.stop();
                  Navigator.of(context).pop();
                },
                child: PrimaryText(
                  text: 'Amen',
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: theme.primaryBase,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
