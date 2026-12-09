import 'dart:convert';
import 'package:voice_assistant/chatgpt_plan/chatgpt_plan_client.dart';
import 'package:voice_assistant/chatgpt_plan/bacy_offline_preferences.dart';
import 'dart:io';
import 'package:voice_assistant/chatgpt_plan/bacy_model_restore.dart';
import 'package:crypto/crypto.dart';
import 'dart:typed_data';
import 'package:voice_assistant/chatgpt_plan/bacy_voice_turn.dart';
import 'package:voice_assistant/chatgpt_plan/bacy_offline_guard.dart';
import 'package:voice_assistant/chatgpt_plan/chatgpt_plan_login.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:voice_assistant/chatgpt_plan/bacy_design_system.dart';
import 'package:voice_assistant/chatgpt_plan/bacy_long_memory.dart';
import 'package:voice_assistant/chatgpt_plan/bacy_modern_shell.dart';

import 'package:archive/archive.dart';
import 'package:voice_assistant/chatgpt_plan/bacy_exports.dart';

class _RealLocalHttp extends HttpOverrides {}

void main() {
  test('restore verifies both size and digest before replacing anything', () async {
    final work = await Directory.systemTemp.createTemp('bacy-model-verify');
    addTearDown(() => work.delete(recursive:true));
    final source=File('${work.path}/backup.gguf');
    final target=File('${work.path}/installed.gguf');
    await source.writeAsString('model');
    await target.writeAsString('original');
    final digest=sha256.convert(utf8.encode('model')).toString();
    await expectLater(restoreBacyModel(source.openRead(),target,
      expectedBytes:5,expectedSha256:'wrong'),throwsFormatException);
    await expectLater(restoreBacyModel(source.openRead(),target,
      expectedBytes:4,expectedSha256:digest),throwsFormatException);
    expect(await target.readAsString(),'original');
    await restoreBacyModel(source.openRead(),target,expectedBytes:5,expectedSha256:digest);
    expect(await target.readAsString(),'model');
    expect(await source.readAsString(),'model');
    expect(await work.list().length,2);
  });

  test('voice recovery leaves model failures distinguishable', () {
    expect(BacyOfflineGuard.isVoicePhase('Offline speech synthesis'), isTrue);
    expect(BacyOfflineGuard.isVoicePhase('Offline speech recognition'), isTrue);
    expect(BacyOfflineGuard.isVoicePhase('Gemma model loading'), isFalse);
    expect(BacyOfflineGuard.isVoicePhase(null), isFalse);
  });

  Stream<String> events(List<Map<String, Object?>> frames) =>
      Stream.fromIterable([for (final frame in frames) ...['data: ${jsonEncode(frame)}', '']]);

  test('ChatGPT displays a completed answer even when no deltas arrive', () async {
    final answer = await readChatGptText(events([
      {'type': 'response.completed', 'response': {'output': [
        {'type': 'reasoning'},
        {'type': 'message', 'content': [{'type': 'output_text', 'text': 'Ready to talk.'}]},
      ]}},
    ]));
    expect(answer, 'Ready to talk.');
  });

  test('ChatGPT streams text and preserves the final refusal rather than losing the reply', () async {
    final streamed = <String>[];
    final answer = await readChatGptText(events([
      {'type': 'response.refusal.delta', 'delta': 'I can’t'},
      {'type': 'response.completed', 'response': {'output': [
        {'type': 'message', 'content': [{'type': 'refusal', 'refusal': 'I can’t do that.'}]},
      ]}},
    ]), onDelta: streamed.add);
    expect(streamed, ['I can’t']);
    expect(answer, 'I can’t do that.');
  });

  test('ChatGPT does not mark an interrupted stream as a successful reply', () async {
    await expectLater(readChatGptText(events([
      {'type': 'response.output_text.delta', 'delta': 'Not finished'},
      {'type': 'response.incomplete'},
    ])), throwsStateError);
  });

  test('hands-free voice waits for speech then a long pause', () {
    Uint8List pcm(int frames,int sample) {
      final bytes=ByteData(frames*640);
      for(var i=0;i<bytes.lengthInBytes;i+=2){bytes.setInt16(i,sample,Endian.little);}
      return bytes.buffer.asUint8List();
    }
    final turn=BacyVoiceTurn();
    expect(turn.add(pcm(50,0)),BacyVoiceEdge.continueListening);
    expect(turn.add(pcm(20,1800)),BacyVoiceEdge.continueListening);
    expect(turn.add(pcm(54,0)),BacyVoiceEdge.continueListening);
    expect(turn.add(pcm(1,0)),BacyVoiceEdge.endSpeech);
    expect(BacyVoiceTurn().add(pcm(600,0)),BacyVoiceEdge.noSpeech);
  });

  test('offline profile maps real saved preferences and bounds Qwen by reply style', () {
    final p=BacyOfflinePreferences.fromJson('{"address":"Basani","style":"casual and direct","length":"brief","unrelated":"secret"}');
    expect(p.prompt,contains('Address the owner as: Basani'));
    expect(p.prompt,contains('Speaking style: casual and direct'));
    expect(p.prompt,isNot(contains('secret')));
    expect(p.qwenTokenLimit,128);
    expect(BacyOfflinePreferences.fromJson('{"length":"Detailed"}').qwenTokenLimit,512);
    expect(BacyOfflinePreferences.fromJson('broken').qwenTokenLimit,256);
  });

  test('offline native operation interruption survives a new guard instance',()async{
    final dir=await Directory.systemTemp.createTemp('bacy-guard-test');
    try{
      final file=File(dir.path+'/native-operation.pending');
      final first=BacyOfflineGuard(file);
      expect(await first.interrupted(),isNull);
      for(final phase in ['Qwen model loading','Gemma model loading','Offline speech recognition','Offline speech synthesis']){
        await first.begin(phase);
        final restarted=BacyOfflineGuard(file);
        expect(await restarted.interrupted(),phase);
        await restarted.finish();
        expect(await restarted.interrupted(),isNull);
      }
    }finally{await dir.delete(recursive:true);}
  });
  TestWidgetsFlutterBinding.ensureInitialized();
  test('browser return and account approval are separate sign-in states', () async {
    final stages=<String>[];
    final browser=_RealLocalHttp().createHttpClient(null)..findProxy=(_)=>'DIRECT';
    try {
      final attempt=ChatGptPlanLogin().signIn(
        stableHostId:'urn:uuid:127c88c2-d680-4231-b136-eb424f649cea',
        onStage:stages.add,
        sha256:(bytes)=>sha256.convert(bytes).bytes,
        openSystemBrowser:(authorization) async {
          final parameters=authorization.queryParameters;
          final callback=Uri.parse(parameters['redirect_uri']!).replace(queryParameters:{
            'state':parameters['state']!, 'error':'access_denied',
          });
          final request=await browser.getUrl(callback);
          final response=await request.close();
          expect(response.statusCode,200);
          await response.drain<void>();
        },
        validateIdentity:(_,__,___) async => fail('Must not validate a declined sign-in'),
        persistSecurely:(_) async => fail('Must not save a declined sign-in'),
      );
      await expectLater(attempt,throwsA(isA<StateError>()));
      expect(stages,['Waiting for you to approve in Chrome…','Browser returned. Checking ChatGPT approval…']);
    } finally { browser.close(force:true); }
  });
  test('real loopback callback checks full authority, state, path and method',()async{
    final server=await HttpServer.bind(InternetAddress.loopbackIPv4,0);
    final redirect=Uri.parse('http://127.0.0.1:'+server.port.toString()+'/auth/callback');
    final client=_RealLocalHttp().createHttpClient(null)..findProxy=(_)=>'DIRECT';
    final subscription=server.listen((request)async{
      final accepted=ChatGptPlanLogin.validCallback(request,redirect,'expected-state');
      request.response.statusCode=accepted?200:400;
      await request.response.close();
    });
    Future<int> check(Uri uri,{String method='GET',String? host})async{
      final request=await client.openUrl(method,uri);
      if(host!=null)request.headers.set(HttpHeaders.hostHeader,host);
      final response=await request.close();
      await response.drain<void>();
      return response.statusCode;
    }
    try{
      final valid=redirect.replace(queryParameters:{'code':'test-code','state':'expected-state','client_id':'test-client'});
      expect(await check(valid),200);
      expect(await check(valid.replace(queryParameters:{'code':'test-code','state':'wrong'})),400);
      expect(await check(valid.replace(path:'/wrong')),400);
      expect(await check(valid,method:'POST'),400);
      expect(await check(valid,host:'127.0.0.1:1'),400);
      expect(await check(valid.replace(query:'code=test&state=expected-state&state=other')),400);
      expect(await check(valid.replace(queryParameters:{'error':'access_denied','state':'expected-state'})),200);
      expect(await check(valid.replace(queryParameters:{'state':'expected-state'})),400);
      expect(await check(valid.replace(queryParameters:{'code':'test','error':'access_denied','state':'expected-state'})),400);
    }finally{
      client.close(force:true);
      await server.close(force:true);
      await subscription.cancel();
    }
  });
  test('local creation produces real PDF and OOXML ZIP documents', () async {
    final pdf=await BacyExports.pdf('BACY','Test document');
    expect(String.fromCharCodes(pdf.take(4)), '%PDF');
    final doc=ZipDecoder().decodeBytes(BacyExports.docx('BACY','Test & text'));
    expect(doc.files.any((f)=>f.name=='word/document.xml'),isTrue);
    final sheet=ZipDecoder().decodeBytes(BacyExports.xlsx('a\tb\n1\t2'));
    expect(sheet.files.any((f)=>f.name=='xl/worksheets/sheet1.xml'),isTrue);
    expect(BacyExports.xml('<a>&'),'&lt;a&gt;&amp;');
  });
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    BacyAppearanceStore.state.value = const BacyAppearance(BacyTheme.system, Color(0xFF676F60));
  });

  test('all theme variants produce readable on-surface text and accessible controls', () {
    for (final mode in BacyTheme.values) {
      for (final system in Brightness.values) {
        final theme=BacyDesign.theme(mode,const Color(0xFF6954A3),system);
        final background=theme.colorScheme.surface.computeLuminance();
        final foreground=theme.colorScheme.onSurface.computeLuminance();
        final ratio=(background>foreground?(background+.05)/(foreground+.05):(foreground+.05)/(background+.05));
        expect(ratio,greaterThanOrEqualTo(4.5),reason:mode.name);
        expect(theme.materialTapTargetSize,MaterialTapTargetSize.padded);
        expect(theme.useMaterial3,isTrue);
      }
    }
  });
  test('appearance choice persists in encrypted storage adapter',() async {
    const value=BacyAppearance(BacyTheme.lavender,Color(0xFF315C8A));
    await BacyAppearanceStore.save(value);
    BacyAppearanceStore.state.value=const BacyAppearance(BacyTheme.system,Colors.black);
    await BacyAppearanceStore.load();
    expect(BacyAppearanceStore.state.value.mode,BacyTheme.lavender);
    expect(BacyAppearanceStore.state.value.accent,value.accent);
  });
  testWidgets('orbit shell keeps models and account tools on the main surface', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360,720));
    addTearDown(()=>tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home:const MediaQuery(
      data:MediaQueryData(size:Size(360,720),disableAnimations:true),
      child:BacyModernShell(child:Text('Original voice surface')),
    )));
    await tester.pumpAndSettle();
    for(final name in ['ChatGPT','Gemini','Qwen','Gemma']){
      expect(find.text(name),findsOneWidget);
    }
    expect(find.text('Connect ChatGPT'),findsOneWidget);
    expect(find.byType(NavigationBar),findsNothing);
    await tester.tap(find.text('Gemini'));
    await tester.pumpAndSettle();
    expect(find.text('Original voice surface'),findsOneWidget);
    await tester.tap(find.byTooltip('Tools and settings'));
    await tester.pumpAndSettle();
    for(final name in ['Connected apps','Wi-Fi','Settings']){
      expect(find.text(name),findsOneWidget);
    }
    await tester.tap(find.text('Connected apps'));
    await tester.pumpAndSettle();
    expect(find.text('Google'),findsOneWidget);
    expect(find.text('Connect'),findsNWidgets(3));
    expect(find.text('Test connection'),findsNothing);
    expect(find.text('Official guide'),findsNothing);
    expect(tester.takeException(),isNull);
  });
  testWidgets('plugin settings use the actual stored three-slot configuration', (tester) async {
    await tester.pumpWidget(MaterialApp(home:const BacyPluginSettings()));
    await tester.pumpAndSettle();
    expect(find.text('No MCP servers configured'),findsOneWidget);
    await tester.ensureVisible(find.text('Add plugin'));
    await tester.tap(find.text('Add plugin'));
    await tester.pumpAndSettle();
    expect(find.text('HTTPS MCP endpoint'),findsOneWidget);
    expect(find.text('Save plugin'),findsOneWidget);
    expect(tester.takeException(),isNull);
  });
  testWidgets('theme selection and preview are separate from applying changes', (tester) async {
    await tester.pumpWidget(MaterialApp(home:const BacyThemeSettings()));
    await tester.ensureVisible(find.text('Lavender'));
    await tester.tap(find.text('Lavender'));
    await tester.pumpAndSettle();
    expect(BacyAppearanceStore.state.value.mode,BacyTheme.system);
    expect(tester.takeException(),isNull);
  });

  test('recall ranks relevant old records and excludes secrets and recent duplicates', () {
    const history = [
      {'role':'user','content':'My garden has a lemon tree.'},
      {'role':'user','content':'My project uses Cloudflare Workers.'},
      {'role':'assistant','content':'Cloudflare can run edge functions.'},
      {'role':'user','content':'My Cloudflare password is example-secret.'},
    ];
    final result=BacyRecall.context('What did I say about Cloudflare Workers?',history,
      recent:[history[2]]);
    expect(result,contains('My project uses Cloudflare Workers.'));
    expect(result,isNot(contains('lemon tree')));
    expect(result,isNot(contains('example-secret')));
    expect(result,isNot(contains('edge functions')));
  });
  test('offline encrypted pages keep old exchanges outside the visible history', () async {
    final memory=BacyOfflineMemory();
    await memory.migrate();
    await memory.appendExchange('The observatory project is called Northstar.','Noted.');
    for(var i=0;i<52;i++){
      await memory.appendExchange('Daily record $i','Recorded $i.');
    }
    final recent=await memory.recent(limit:10);
    expect(recent.length,10);
    expect(recent.any((m)=>m['content']!.contains('Northstar')),isFalse);
    final recall=await memory.recall('What was the observatory project called?',recent);
    expect(recall,contains('Northstar'));
  });
}
