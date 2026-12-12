"""Owner-controlled voice budget estimate, not LiveKit billing data."""
from pathlib import Path
import sys

DART = r'''import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class VoiceBudget {
  static final instance = VoiceBudget();
  static const storage = FlutterSecureStorage();
  static const key = 'bacy10_estimated_voice_remaining_seconds';
  final remaining = ValueNotifier<int?>(null);
  final Stopwatch _clock = Stopwatch();
  Timer? _timer;
  int? _base;
  Future<void> _queue = Future.value();

  static int estimate(int baseline, int elapsed) =>
    (baseline - elapsed).clamp(0, baseline).toInt();

  Future<void> _serial(Future<void> Function() op) {
    final next = _queue.then((_) => op());
    _queue = next.catchError((Object _) {});
    return next;
  }

  Future<void> load() => _serial(() async {
    if (_clock.isRunning) return;
    _base = int.tryParse(await storage.read(key:key) ?? '');
    remaining.value = _base;
  });

  Future<void> setBaseline(int minutes) => _serial(() async {
    if (minutes < 0 || minutes > 100000) throw ArgumentError('Invalid budget');
    _base = minutes * 60;
    if (_clock.isRunning) _clock.reset();
    await storage.write(key:key,value:_base.toString());
    remaining.value = _base;
  });

  Future<void> clear() => _serial(() async {
    _base = null;
    await storage.delete(key:key);
    remaining.value = null;
  });

  Future<void> start() => _serial(() async {
    if (_clock.isRunning) return;
    _base = int.tryParse(await storage.read(key:key) ?? '');
    remaining.value = _base;
    _clock.reset();
    _clock.start();
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds:5), (_) {
      unawaited(_serial(_checkpoint).catchError((Object _) {}));
    });
  });

  Future<void> _checkpoint() async {
    if (!_clock.isRunning || _base == null) return;
    final value = estimate(_base!, _clock.elapsed.inSeconds);
    remaining.value = value;
    await storage.write(key:key,value:value.toString());
  }

  Future<void> stop() => _serial(() async {
    if (!_clock.isRunning) return;
    _timer?.cancel();
    _timer = null;
    await _checkpoint();
    _clock.stop();
    _base = remaining.value;
    _clock.reset();
  });

  static bool mayRejoin(String detail) {
    final error = detail.toLowerCase();
    return !const ['401','402','403','429','quota','limit reached',
      'resource_exhausted','unauthorized','unauthorised','permission denied',
      'billing','payment','exhausted','pairing','authentication','token',
      'kicked','removed','duplicate identity','duplicate_identity',
      'room deleted','room_deleted'].any(error.contains);
  }

  static String? warning(int? seconds) {
    if (seconds == null) return null;
    if (seconds == 0) return 'Estimated voice budget exhausted. Check official billing.';
    if (seconds <= 15 * 60) return 'Estimated voice budget low: ${(seconds / 60).ceil()} min left.';
    return null;
  }
}
'''
SCREEN = r'''import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../support/bacy10_voice_budget.dart';

class BacyVoiceBudgetScreen extends StatefulWidget {
  const BacyVoiceBudgetScreen({super.key});
  @override
  State<BacyVoiceBudgetScreen> createState() => _BacyVoiceBudgetState();
}
class _BacyVoiceBudgetState extends State<BacyVoiceBudgetScreen> {
  final editor = TextEditingController();
  String status = '';
  @override
  void initState() {super.initState();VoiceBudget.instance.load().catchError((Object _){});}
  @override
  void dispose() {editor.dispose();super.dispose();}
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar:AppBar(title:const Text('Voice minutes')),
    body:ListView(padding:const EdgeInsets.all(20),children:[
      const Text('Local estimate — not an official billing balance. Enter the remaining minutes shown in your LiveKit dashboard. Only this app’s connected time is counted; other devices, billing minimums and provider usage may differ. Update the baseline after checking your dashboard.'),
      const SizedBox(height:16),
      ValueListenableBuilder<int?>(valueListenable:VoiceBudget.instance.remaining,
        builder:(context,seconds,_)=>Text(seconds==null?'No baseline entered':'Estimated remaining: ${(seconds/60).ceil()} minutes',
          style:Theme.of(context).textTheme.headlineSmall)),
      const SizedBox(height:12),
      TextField(controller:editor,keyboardType:TextInputType.number,
        inputFormatters:[FilteringTextInputFormatter.digitsOnly],
        decoration:const InputDecoration(labelText:'Dashboard remaining minutes')),
      FilledButton(onPressed:()async{
        final value=int.tryParse(editor.text);
        if(value==null||value<0||value>100000){setState(()=>status='Enter valid remaining minutes.');return;}
        try {await VoiceBudget.instance.setBaseline(value);
          if(mounted)setState(()=>status='Estimate updated.');
        }catch(_){if(mounted)setState(()=>status='Could not save estimate.');}
      },child:const Text('Save baseline')),
      TextButton(onPressed:()async{await launchUrl(Uri.parse('https://cloud.livekit.io/'),mode:LaunchMode.externalApplication);},child:const Text('Open official LiveKit dashboard')),
      TextButton(onPressed:()async{try{await VoiceBudget.instance.clear();if(mounted)setState(()=>status='Estimate disabled.');}catch(_){if(mounted)setState(()=>status='Could not clear estimate.');}},child:const Text('Disable estimate')),
      Text(status),
      const Text('A low-budget warning appears during connected voice sessions at 15 minutes or less. This does not automatically switch accounts or incur a charge.'),
    ]),
  );
}
class BacyVoiceBudgetNotice extends StatelessWidget {
  const BacyVoiceBudgetNotice({super.key});
  @override
  Widget build(BuildContext context)=>ValueListenableBuilder<int?>(
    valueListenable:VoiceBudget.instance.remaining,
    builder:(context,seconds,_) {
      final message=VoiceBudget.warning(seconds);
      if(message==null)return const SizedBox.shrink();
      return SafeArea(child:Align(alignment:Alignment.topCenter,
        child:Material(color:const Color(0xFF342B1B),borderRadius:BorderRadius.circular(10),
          child:Padding(padding:const EdgeInsets.all(10),child:Text(message,style:const TextStyle(color:Color(0xFFFFE6AF)))))));
    });
}
'''
TEST = r'''import 'package:flutter_test/flutter_test.dart';
import '../lib/support/bacy10_voice_budget.dart';
void main() {
  test('budget estimate uses actual elapsed seconds and never below zero',(){
    expect(VoiceBudget.estimate(1000,30),970);
    expect(VoiceBudget.estimate(20,30),0);
    expect(VoiceBudget.estimate(0,0),0);
  });
  test('automatic rejoin never retries explicit auth or quota errors',(){
    expect(VoiceBudget.mayRejoin('network timeout'),isTrue);
    for(final error in ['429','quota exhausted','403','invalid pairing','billing','room deleted']){
      expect(VoiceBudget.mayRejoin(error),isFalse);
    }
  });
  test('warnings are labelled estimates and require a baseline',(){
    expect(VoiceBudget.warning(null),isNull);
    expect(VoiceBudget.warning(901),isNull);
    expect(VoiceBudget.warning(900),contains('Estimated'));
    expect(VoiceBudget.warning(0),contains('official billing'));
  });
}
'''
def once(path, old, new):
    s=path.read_text()
    if s.count(old)!=1: raise RuntimeError(f'Unexpected budget anchor {path}: {old[:60]}')
    path.write_text(s.replace(old,new,1))

def apply(mobile):
    (mobile/'lib/support/bacy10_voice_budget.dart').write_text(DART)
    (mobile/'lib/screens/bacy10_voice_budget_screen.dart').write_text(SCREEN)
    (mobile/'test/bacy10_voice_budget_test.dart').write_text(TEST)
    ctrl=mobile/'lib/controllers/app_ctrl.dart'
    once(ctrl,"import '../support/bacy10_cloud_memory.dart';","import '../support/bacy10_cloud_memory.dart';\nimport '../support/bacy10_voice_budget.dart';")
    once(ctrl,'      case sdk.ConnectionState.connected:\n        appScreenState = AppScreenState.agent;',
         '      case sdk.ConnectionState.connected:\n        VoiceBudget.instance.start().catchError((Object _) {});\n        appScreenState = AppScreenState.agent;')
    once(ctrl,'      case sdk.ConnectionState.disconnected:\n        if (appScreenState == AppScreenState.agent)',
         '      case sdk.ConnectionState.disconnected:\n        VoiceBudget.instance.stop().catchError((Object _) {});\n        if (appScreenState == AppScreenState.agent)')
    settings=mobile/'lib/screens/bacy10_provider_settings_screen.dart'
    once(settings,"import 'bacy10_owner_instructions_screen.dart';","import 'bacy10_owner_instructions_screen.dart';\nimport 'bacy10_voice_budget_screen.dart';")
    once(settings,"          title:const Text('Owner instructions',style:TextStyle(color:Colors.white)),","          title:const Text('Owner instructions',style:TextStyle(color:Colors.white)),")
    once(settings,"        ListTile(\n          leading:const Icon(Icons.hub_outlined", """        ListTile(
          leading:const Icon(Icons.timer_outlined,color:Color(0xFFBEE7FC)),
          title:const Text('Voice minutes',style:TextStyle(color:Colors.white)),
          subtitle:const Text('Local usage estimate and low-minute warnings',style:TextStyle(color:Color(0xFFABBFCC))),
          onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const BacyVoiceBudgetScreen())),
        ),
        ListTile(
          leading:const Icon(Icons.hub_outlined""")
    screen=mobile/'lib/screens/agent_screen.dart'
    once(screen,"import 'bacy10_provider_settings_screen.dart';","import 'bacy10_provider_settings_screen.dart';\nimport 'bacy10_voice_budget_screen.dart';")
    once(screen,"              const Positioned.fill(child: BacyResultsPanel()),","              const Positioned.fill(child: BacyResultsPanel()),\n              const Positioned(top:65,left:16,right:16,child:BacyVoiceBudgetNotice()),")

    # One automatic rejoin following an established, unexpectedly lost call.
    # No account rotation, no repeated loops, and no restart after hang-up.
    once(ctrl,"  void connect() async {","""  Timer? _voiceRejoinTimer;
  bool _voiceRejoinUsed = false;
  bool _voiceHangupRequested = false;

  void _cancelVoiceRejoin() {
    _voiceRejoinTimer?.cancel();
    _voiceRejoinTimer = null;
  }

  void _scheduleVoiceRejoin() {
    final detail = (session.error?.message ?? session.agent.error?.message ?? '');
    if (_voiceHangupRequested || _hasCleanedUp || _voiceRejoinUsed ||
        isSessionStarting || !VoiceBudget.mayRejoin(detail)) return;
    _voiceRejoinUsed = true;
    _cancelVoiceRejoin();
    _voiceRejoinTimer = Timer(const Duration(seconds: 2), () {
      _voiceRejoinTimer = null;
      if (_voiceHangupRequested || _hasCleanedUp || isSessionStarting ||
          appScreenState != AppScreenState.agent ||
          session.connectionState != sdk.ConnectionState.disconnected ||
          !VoiceBudget.mayRejoin(session.error?.message ?? session.agent.error?.message ?? '')) return;
      connect(automatic: true);
    });
  }

  void connect({bool automatic = false}) async {
    if (isSessionStarting || _hasCleanedUp) return;
    _cancelVoiceRejoin();
    if (!automatic) {
      _voiceHangupRequested = false;
      _voiceRejoinUsed = false;
    }""")
    once(ctrl,"  Future<void> disconnect() async {","""  Future<void> disconnect() async {
    _voiceHangupRequested = true;
    _cancelVoiceRejoin();""")
    once(ctrl,"    _hasCleanedUp = true;","""    _hasCleanedUp = true;
    _voiceHangupRequested = true;
    _cancelVoiceRejoin();""")
    once(ctrl,"    _lastConnectionState = state;","""    final previous = _lastConnectionState;
    _lastConnectionState = state;""")
    once(ctrl,"        VoiceBudget.instance.start().catchError((Object _) {});","""        _cancelVoiceRejoin();
        VoiceBudget.instance.start().catchError((Object _) {});""")
    once(ctrl,"        VoiceBudget.instance.stop().catchError((Object _) {});","""        VoiceBudget.instance.stop().catchError((Object _) {});
        if (previous == sdk.ConnectionState.connected ||
            previous == sdk.ConnectionState.reconnecting) {
          _scheduleVoiceRejoin();
        }""")

if __name__=='__main__':
    apply(Path(sys.argv[1]))
