// Pure selection policy. No hard-coded model availability, provider fallback,
// account rotation or automatic retry on a plan quota error.
class ChatGptModelPolicy {
  final String everydayModel;
  final String reasoningModel;

  ChatGptModelPolicy({
    required List<Map<String, String>> accountCatalog,
    required this.everydayModel,
    required this.reasoningModel,
  }) {
    final available = accountCatalog.map((m) => m['slug']).toSet();
    if (everydayModel.trim().isEmpty || reasoningModel.trim().isEmpty ||
        !available.contains(everydayModel) ||
        !available.contains(reasoningModel)) {
      throw ArgumentError('Select models from the current account catalog.');
    }
  }

  String select(String message, {bool? deepReasoning}) {
    final complex = deepReasoning ?? (message.runes.length > 1800 ||
      RegExp(r'\b(debug|prove|derive|audit|root cause|step.by.step|deep research)\b',
          caseSensitive: false).hasMatch(message));
    return complex ? reasoningModel : everydayModel;
  }

  // Limit the transmitted context, never delete the owner's saved history.
  // Preserve complete recent messages; never silently truncate the latest query.
  static List<Map<String, String>> recentContext(
    List<Map<String, String>> fullHistory, {int characterBudget = 16000}
  ) {
    if (characterBudget < 1) throw ArgumentError('Invalid context budget.');
    if (fullHistory.isEmpty || fullHistory.last['role'] != 'user') {
      throw ArgumentError('The newest message must be from the user.');
    }
    final result = <Map<String, String>>[];
    var used = 0;
    for (final item in fullHistory.reversed) {
      final role = item['role'];
      final content = item['content'];
      if ((role != 'user' && role != 'assistant') ||
          content == null || content.trim().isEmpty) {
        throw ArgumentError('Invalid conversation message.');
      }
      final size = content.runes.length;
      if (result.isNotEmpty && used + size > characterBudget) break;
      result.add(Map<String, String>.unmodifiable(item));
      used += size;
    }
    return List<Map<String, String>>.unmodifiable(result.reversed);
  }
}
