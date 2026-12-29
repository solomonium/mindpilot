import 'package:mindpilot/export.dart';
import 'agentic_facade.dart';
import 'models/agent_action.dart';

/// Generates context-aware spoken prayers and saves reflections via MindPilot's agentic engine.
class PrayerPartnerService {
  static final PrayerPartnerService _instance = PrayerPartnerService._internal();
  factory PrayerPartnerService() => _instance;
  PrayerPartnerService._internal();

  static const String _systemInstruction = '''
You are MindPilot's Prayer Partner—a warm, calm, and deeply empathetic spiritual companion.
Your goal is to offer a short, sincere, spoken prayer (roughly 60-90 words, 20-30 seconds aloud) tailored to the user's current moment, time of day, and optional prayer request.

Guidelines:
- You may use get_user_context or search_wisdom_quotes silently if helpful to personalize the prayer with their mood, tasks, or a brief encouraging scripture/truth.
- Speak directly in prayer voice (e.g., "Heavenly Father..." or "Lord, thank You for...")—do NOT include preamble like "Here is a prayer for you:".
- Output plain, natural spoken text ONLY. Never use markdown symbols (*, #, _, `) or bullet points.
- End warmly with "Amen."
''';

  /// Generates a personalized short prayer using the agentic loop.
  Future<String> generatePrayer({
    required String userName,
    String? intent,
    String? calendarSummary,
    BuildContext? context,
  }) async {
    final timeOfDay = TimeTeller.tellTimeOfTheDay();
    final firstName = userName.trim().isEmpty
        ? 'Friend'
        : userName.trim().split(' ').first;

    final buffer = StringBuffer()
      ..writeln('User first name: $firstName')
      ..writeln('Time of day greeting: $timeOfDay');

    if (intent != null && intent.trim().isNotEmpty) {
      buffer.writeln('Prayer focus requested by user: "${intent.trim()}"');
    } else {
      buffer.writeln(
        'Prayer focus: A grounding, peaceful daily prayer for clarity, strength, and gratitude.',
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
        return cleaned;
      }
    } catch (e) {
      safePrint('PrayerPartnerService generatePrayer error: $e');
    }

    return _fallbackPrayer(firstName, timeOfDay, intent);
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

  String _fallbackPrayer(String firstName, String timeOfDay, String? intent) {
    final focusPhrase = (intent != null && intent.trim().isNotEmpty)
        ? 'especially for ${intent.trim()}'
        : 'for peace, clarity, and steady strength today';

    return 'Lord, thank You for this ${timeOfDay.toLowerCase()} and for $firstName. '
        'We lift up the hours ahead, asking $focusPhrase. '
        'Quiet any anxious thoughts, guide every decision with wisdom, and fill this moment with Your calm presence. Amen.';
  }
}
