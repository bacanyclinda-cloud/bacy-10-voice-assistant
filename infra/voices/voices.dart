import 'dart:convert';

class LibraryVoice {
  final String key, name, provider, accent, gender, description, rate;
  const LibraryVoice(this.key,this.name,this.provider,this.accent,this.gender,this.description,this.rate);
  bool get inference => key.contains(':');
  bool matches(String query,String region,String sex,String service) {
    if (region.isNotEmpty && accent!=region || sex.isNotEmpty && gender!=sex || service.isNotEmpty && provider!=service) return false;
    final haystack='$name $provider $accent $gender $description $key'.toLowerCase();
    return query.trim().toLowerCase().split(RegExp(r'\s+')).every(haystack.contains);
  }
}
const originalVoice=LibraryVoice('voice1','Enceladus','Gemini Live','British','','Original BACY voice','Existing configuration');
final bacyVoices=<LibraryVoice>[
  originalVoice,
  const LibraryVoice('voice2','Puck','Gemini Live','Unspecified','','Alternate • reconnects','Existing configuration'),
  const LibraryVoice('voice3','Florence','ElevenLabs','Unspecified','Female','Existing key required • reconnects','Separate existing account'),
  for (final v in jsonDecode(r'''__ROWS__''') as List)
    LibraryVoice(v['model']+':'+v['id'],v['name'],v['provider'],v['accent'],v['gender'],v['note'],'\$${v["price"]} / 1M characters'),
];
final voiceIndex={for(final v in bacyVoices) v.key:v};
