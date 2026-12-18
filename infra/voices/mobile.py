from pathlib import Path
import json,sys,shutil
base=Path(sys.argv[1])
here=Path(__file__).parent
def edit(rel,old,new):
 p=base/rel
 s=p.read_text()
 assert s.count(old)==1,(rel,old)
 p.write_text(s.replace(old,new))
edit('pubspec.yaml','4.4.0+49','4.5.0+50')
edit('android/app/build.gradle','za.co.bacy10.personalassistant.voice44','za.co.bacy10.personalassistant.voice45')
edit('android/app/src/main/AndroidManifest.xml','android:label="BACY Voice 4.4"','android:label="BACY Voice 4.5"')
catalog=(here/'verified.json').read_text()
assert "'''" not in catalog
(base/'lib/support/voices.dart').write_text((here/'voices.dart').read_text().replace('__ROWS__',catalog))
shutil.copy(here/'library_screen.dart',base/'lib/screens/voice_library.dart')
a='lib/controllers/app_ctrl.dart'
edit(a,"import 'dart:async';","import '../support/voices.dart';\nimport 'dart:async';")
edit(a,'  bool _changingVoice = false;','  bool _changingVoice = false;\n'+(here/'controller.dart').read_text())
edit(a,"!['voice1','voice2','voice3'].contains(chosen) || _changingVoice","!voiceIndex.containsKey(chosen) || _changingVoice")
edit(a,"selectedVoice=['voice1','voice2','voice3'].contains(v)","selectedVoice=voiceIndex.containsKey(v)")
edit(a,"if(data['action']!='switch' ||", """if (data['action']=='active' && voiceIndex.containsKey(chosen)) {
          await acceptVoice(chosen,data['message']?.toString()??'Voice selected.');
          return jsonEncode({'ok':true});
        }
        if (data['action']=='notice') {
          voiceNotice=data['message']?.toString();
          if (!_hasCleanedUp) notifyListeners();
          return jsonEncode({'ok':true});
        }
        if(data['action']!='switch' ||""")
edit(a,"!['voice1','voice2','voice3'].contains(chosen))","!voiceIndex.containsKey(chosen))")
edit(a,"{'ok':true, ...cfg}","{'ok':true,'voice_library':1, ...cfg}")
edit(a,"Bring BACY Voice 4.4","Bring BACY Voice 4.5")
f='lib/screens/agent_screen.dart'
edit(f,"import 'dart:math' show max;","import 'voice_library.dart';\nimport 'dart:math' show max;")
s=(base/f).read_text()
a0=s.index('                  PopupMenuButton<String>')
b=s.index('              Positioned(top: 8, right: 8',a0)
edit(f,s[a0:b],"""                  IconButton(tooltip:'Voice library',icon:const Icon(Icons.record_voice_over_rounded),
                    onPressed:()=>Navigator.of(ctx).push(MaterialPageRoute(builder:(_)=>VoiceLibrary(controller))))),
              )),
              Positioned(top:60,left:16,right:16,child:SafeArea(child:Selector<AppCtrl,String?>(
                selector:(_,c)=>c.voiceNotice,builder:(context,message,_)=>message==null?const SizedBox.shrink():
                  VoiceNotice(key:ValueKey(message),message:message,controller:context.read<AppCtrl>())))),
""")
shutil.copy(here/'library_test.dart',base/'test/library_test.dart')
