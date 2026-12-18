import 'package:flutter_test/flutter_test.dart';
import '../lib/support/voices.dart';
void main(){
  test('One stable key per voice and original preserved',(){
    expect(voiceIndex.length,bacyVoices.length);
    expect(voiceIndex['voice1']!.name,'Enceladus');
    expect(voiceIndex['voice2']!.name,'Puck');
    expect(voiceIndex['voice3']!.name,'Florence');
    for(final v in bacyVoices.where((v)=>v.inference)){
      expect(v.key.split(':'),hasLength(2));
      expect(v.rate,contains('1M'));
      expect(v.matches(v.name.toLowerCase(),v.accent,v.gender,v.provider),isTrue);
      expect(v.matches('','impossible region','',''),isFalse);
    }
  });
  test('English catalog supports accent and provider filtering',(){
    for(final accent in ['British','Indian','American','Irish','Scottish','Australian']){
      expect(bacyVoices.any((v)=>v.inference && v.matches('',accent,'','')),isTrue);
    }
    expect(bacyVoices.any((v)=>v.matches('deep','','Male','AssemblyAI')),isTrue);
    expect(bacyVoices.any((v)=>v.matches('','British','Female','')),isTrue);
  });
}
