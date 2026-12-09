import 'dart:io';

// A native fatal signal cannot be caught by Dart. Persist the phase before
// invoking native inference so the next launch does not automatically repeat it.
class BacyOfflineGuard {
  BacyOfflineGuard(this.file);
  final File file;
  static bool isVoicePhase(String? phase)=>
      phase=='Offline speech synthesis'||phase=='Offline speech recognition';
  Future<String?> interrupted()async{
    if(!await file.exists())return null;
    final phase=(await file.readAsString()).trim();
    return phase.isEmpty?'offline operation':phase;
  }
  Future<void> begin(String phase)async{
    await file.parent.create(recursive:true);
    await file.writeAsString(phase,flush:true);
  }
  Future<void> finish()async{
    if(await file.exists())await file.delete();
  }
}
