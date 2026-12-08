import 'dart:convert';

class BacyOfflinePreferences {
  BacyOfflinePreferences._(this.values);
  final Map<String,String> values;
  static const _fields = {
    'name':'Assistant name',
    'address':'Address the owner as',
    'style':'Speaking style',
    'personality':'Personality',
    'length':'Reply length',
    'preferences':'Other communication preferences',
  };

  factory BacyOfflinePreferences.fromJson(String raw) {
    final values = <String,String>{};
    try {
      final json = jsonDecode(raw);
      if (json is Map) {
        for (final key in _fields.keys) {
          final value = json[key];
          if (value is String && value.trim().isNotEmpty) {
            final clean = value.trim().replaceAll(RegExp(r'[\x00-\x1f]+'), ' ');
            values[key] = String.fromCharCodes(clean.runes.take(key == 'preferences' ? 180 : 60));
          }
        }
      }
    } on FormatException {
      // A damaged preference must not stop either local engine responding.
    }
    return BacyOfflinePreferences._(values);
  }

  int get qwenTokenLimit {
    final length = values['length']?.toLowerCase() ?? '';
    if (RegExp(r'\b(detail(ed)?|long|thorough)\b').hasMatch(length)) return 512;
    if (RegExp(r'\b(short|brief|concise)\b').hasMatch(length)) return 128;
    return 256;
  }

  String get prompt {
    final lines = [for (final e in _fields.entries)
      if (values.containsKey(e.key)) '${e.value}: ${values[e.key]}'];
    if (lines.isEmpty) return '';
    return '\nApply these owner communication preferences where appropriate:\n${lines.join('\n')}\n';
  }
}
