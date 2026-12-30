import 'dart:math';

import 'package:mindpilot/export.dart';
import 'agentic_facade.dart';
import 'models/agent_action.dart';

/// Generates context-aware spoken prayers and saves reflections via MindPilot's agentic engine.
class PrayerPartnerService {
  static final PrayerPartnerService _instance = PrayerPartnerService._internal();
  factory PrayerPartnerService() => _instance;
  PrayerPartnerService._internal();

  final Random _random = Random();
  final List<String> _recentOpenings = [];

  static const List<String> _morningThemes = [
    'gratitude for a new day and clear direction',
    'wisdom, focus, and calm confidence in today’s work',
    'peace of mind, patience, and kindness toward others',
    'strength, protection, and joy for the hours ahead',
    'fresh energy, discernment, and purposeful steps',
  ];

  static const List<String> _eveningThemes = [
    'releasing today’s stress and resting in peace',
    'gratitude for today’s wins, lessons, and grace',
    'quietness of heart, forgiveness, and deep renewal',
    'peaceful sleep, protection overnight, and trust for tomorrow',
    'calm reflection and letting go of any lingering worries',
  ];

  static const String _systemInstruction = '''
You are MindPilot's Prayer Partner—a warm, calm, and deeply empathetic spiritual companion.
Your goal is to offer a short, sincere, spoken prayer (roughly 60-90 words, 20-30 seconds aloud) tailored to the user's current moment, time of day, and optional prayer request.

Guidelines:
- You may use get_user_context or search_wisdom_quotes silently if helpful to personalize the prayer with their mood, tasks, or a brief encouraging scripture/truth.
- Always make each prayer fresh, original, and distinct—never repeat the exact same opening or phrasing from previous prayers.
- If instructed to include a greeting, start with a brief, warm time-appropriate greeting (e.g., "Good morning, <Name>." or "Good evening, <Name>.") and flow immediately into the prayer without asking any question.
- Otherwise, speak directly in prayer voice (e.g., "Heavenly Father..." or "Lord, thank You for...")—do NOT include preamble like "Here is a prayer for you:".
- Output plain, natural spoken text ONLY. Never use markdown symbols (*, #, _, `) or bullet points.
- End warmly with "Amen."
''';

  /// Generates a personalized short prayer using the agentic loop.
  Future<String> generatePrayer({
    required String userName,
    String? intent,
    String? calendarSummary,
    bool includeGreeting = false,
    String? periodOverride,
    BuildContext? context,
  }) async {
    final timeOfDay = _resolveTimeOfDay(periodOverride);
    final firstName = userName.trim().isEmpty
        ? 'Friend'
        : userName.trim().split(' ').first;

    final isEvening = timeOfDay.toLowerCase().contains('evening') ||
        timeOfDay.toLowerCase().contains('night');
    final themes = isEvening ? _eveningThemes : _morningThemes;
    final randomTheme = themes[_random.nextInt(themes.length)];

    final buffer = StringBuffer()
      ..writeln('User first name: $firstName')
      ..writeln('Time of day greeting: $timeOfDay')
      ..writeln('Include time-of-day greeting before starting prayer: $includeGreeting')
      ..writeln('Unique session seed: ${DateTime.now().microsecondsSinceEpoch}');

    if (intent != null && intent.trim().isNotEmpty) {
      buffer.writeln('Prayer focus requested by user: "${intent.trim()}"');
    } else {
      buffer.writeln('Suggested fresh prayer angle: $randomTheme');
    }

    if (_recentOpenings.isNotEmpty) {
      buffer.writeln(
        'Do NOT repeat these recent openings: ${_recentOpenings.join(' | ')}',
      );
    }

    if (calendarSummary != null && calendarSummary.trim().isNotEmpty) {
      buffer.writeln('Today\'s schedule context: $calendarSummary');
    }

    try {
      final result = await AgenticFacade().processMessage(
        userMessage: buffer.toString(),
        conversationHistory: const [],
        context: context,
        customSystemInstruction: _systemInstruction,
      );

      final cleaned = _cleanForSpeech(result.responseText);
      if (cleaned.isNotEmpty) {
        _rememberOpening(cleaned);
        return cleaned;
      }
    } catch (e) {
      safePrint('PrayerPartnerService generatePrayer error: $e');
    }

    return _fallbackPrayer(
      firstName,
      timeOfDay,
      intent,
      includeGreeting: includeGreeting,
    );
  }

  String _resolveTimeOfDay(String? periodOverride) {
    if (periodOverride == 'morning') return 'Good morning';
    if (periodOverride == 'evening') return 'Good evening';
    return TimeTeller.tellTimeOfTheDay();
  }

  void _rememberOpening(String prayer) {
    final snippet = prayer.length > 48 ? prayer.substring(0, 48) : prayer;
    _recentOpenings.add(snippet);
    if (_recentOpenings.length > 5) {
      _recentOpenings.removeAt(0);
    }
  }

  /// Saves the generated prayer into the user's Journal via the agentic JournalTool.
  Future<bool> savePrayerToJournal({
    required String prayerText,
    String? topic,
    BuildContext? context,
  }) async {
    final title = (topic != null && topic.trim().isNotEmpty)
        ? 'Prayer: ${topic.trim()}'
        : 'Daily Prayer';

    final action = AgentAction(
      id: 'prayer_${DateTime.now().millisecondsSinceEpoch}',
      toolName: 'create_journal_entry',
      title: title,
      description: 'Save spoken prayer to Journal',
      arguments: {
        'title': title,
        'content': prayerText,
        'mood': 'Peaceful 🙏',
      },
    );

    final result = await AgenticFacade().executeAction(
      action: action,
      context: context,
    );

    return result['status'] == 'success';
  }

  String _cleanForSpeech(String raw) {
    return raw.replaceAll(RegExp(r'[*#_`>]'), '').trim();
  }

  String _fallbackPrayer(
    String firstName,
    String timeOfDay,
    String? intent, {
    bool includeGreeting = false,
  }) {
    final focusPhrase = (intent != null && intent.trim().isNotEmpty)
        ? 'especially for ${intent.trim()}'
        : 'for peace, clarity, and steady strength';

    final greetingPrefix = includeGreeting ? '$timeOfDay, $firstName. ' : '';
    return '${greetingPrefix}Lord, thank You for this ${timeOfDay.toLowerCase()} and for $firstName. '
        'We lift up the hours ahead, asking $focusPhrase. '
        'Quiet any anxious thoughts, guide every step with wisdom, and fill this moment with Your calm presence. Amen.';
  }
}
