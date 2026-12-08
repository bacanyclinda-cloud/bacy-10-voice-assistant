// Experimental screen, not yet part of the released APK.
// Use a validated account-specific OAuth credential provider.
// No mock messages, LiveKit, backend proxy or paid API-key fallback.
import 'package:flutter/material.dart';
import 'chatgpt_plan_client.dart';
import 'chatgpt_model_policy.dart';

class ChatGptPlanScreen extends StatefulWidget {
  const ChatGptPlanScreen({super.key, required this.authorize,
    required this.disconnect, required this.loadHistory,
    required this.saveHistory, required this.instructions,
    required this.memoryContext, required this.syncTurn});
  final Future<Map<String, dynamic>> Function() authorize;
  final Future<void> Function() disconnect;
  final Future<List<Map<String, String>>> Function() loadHistory;
  final Future<void> Function(List<Map<String, String>>) saveHistory;
  final String instructions;
  final Future<String> Function(String) memoryContext;
  final Future<void> Function(String,String) syncTurn;
  @override
  State<ChatGptPlanScreen> createState() => _ChatGptPlanScreenState();
}

class _ChatGptPlanScreenState extends State<ChatGptPlanScreen> {
  final _composer = TextEditingController();
  ChatGptPlanClient? _client;
  List<Map<String, String>> _models = [];
  List<Map<String, String>> _history = [];
  String? _model;
  String _partial = '';
  String? _error;
  bool _busy = false;
  bool _useMemory = false;

  @override
  void dispose() {
    _composer.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    if (_busy) return;
    setState(() { _busy = true; _error = null; });
    try {
      final grant = await widget.authorize();
      final client = ChatGptPlanClient(
        accessToken: grant['access_token'] as String,
        grantedScopes: (grant['scope'] as String).split(RegExp(r'\s+')).toSet(),
      );
      final models = await client.models();
      if (models.isEmpty) throw StateError('No available models.');
      final history = await widget.loadHistory();
      if (!mounted) return;
      setState(() {
        _client = client;
        _models = models;
        _model = models.first['slug'];
        _history = history;
      });
    } catch (_) {
      if (mounted) setState(() {
        _error = 'Could not connect. Check account permission and internet, then try again.';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _send() async {
    final client = _client;
    final model = _model;
    final message = _composer.text.trim();
    if (_busy || client == null || model == null || message.isEmpty) return;
    final pending = [..._history, {'role': 'user', 'content': message}];
    setState(() { _busy = true; _partial = ''; _error = null; });
    try {
      final context = _useMemory ? await widget.memoryContext(message) : '';
      final answer = await client.respond(
        model: model, history: ChatGptModelPolicy.recentContext(pending),
        instructions: widget.instructions + context,
        onDelta: (delta) {
          if (mounted) setState(() => _partial += delta);
        },
      );
      if (!mounted) return;
      if (answer.trim().isEmpty) throw StateError('Empty response.');
      final complete = [...pending, {'role': 'assistant', 'content': answer}];
      setState(() { _history = complete; _partial = ''; _composer.clear(); });
      try {
        await widget.saveHistory(complete);
        if (_useMemory) await widget.syncTurn(message, answer);
      } catch (_) {
        if (mounted) setState(() => _error =
          'Response received, but saving conversation history failed.');
      }
    } catch (_) {
      if (mounted) setState(() {
        _partial = '';
        _error = 'Response failed. Check your connection or plan allowance. Your draft is retained.';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _disconnect() async {
    if (_busy) return;
    setState(() {
      _busy = true; _client = null; _models = []; _model = null;
      _history = []; _partial = ''; _error = null; _composer.clear(); _useMemory = false;
    });
    try { await widget.disconnect(); }
    catch (_) {
      if (mounted) setState(() => _error =
        'Disconnected from this screen. Remote sign-out was not confirmed.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final connected = _client != null;
    return Scaffold(
      appBar: AppBar(title: const Text('BACY 10'), actions: [
        if (connected) IconButton(onPressed: _busy ? null : _disconnect,
          icon: const Icon(Icons.logout), tooltip: 'Disconnect ChatGPT'),
      ]),
      body: SafeArea(child: Column(children: [
        if (_busy) const LinearProgressIndicator(),
        if (!connected) Padding(padding: const EdgeInsets.all(24),
          child: Column(children: [
            const Text('Connect your ChatGPT plan. Usage limits apply.'),
            const SizedBox(height: 12),
            FilledButton(onPressed: _busy ? null : _connect,
              child: const Text('Continue with ChatGPT')),
          ])),
        if (connected) Padding(padding: const EdgeInsets.all(12),
          child: DropdownButton<String>(
            isExpanded: true, value: _model,
            onChanged: _busy ? null : (value) => setState(() => _model = value),
            items: _models.map((m) => DropdownMenuItem<String>(
              value: m['slug'], child: Text(m['display_name'] ?? m['slug']!),
            )).toList(),
          )),
        if (connected) SwitchListTile.adaptive(
          title: const Text('Use existing BACY memory'),
          subtitle: const Text('Send relevant saved facts to OpenAI and sync new turns to BACY cloud memory.'),
          value: _useMemory,
          onChanged: _busy ? null : (value) => setState(() => _useMemory = value),
        ),
        if (_error != null) Padding(padding: const EdgeInsets.all(12),
          child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
        Expanded(child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ..._history.map((m) => Padding(padding: const EdgeInsets.only(bottom: 16),
              child: SelectableText('${m['role'] == 'user' ? 'You' : 'BACY 10'}: ${m['content']}'))),
            if (_partial.isNotEmpty) SelectableText('BACY 10: $_partial'),
          ],
        )),
        if (connected) Padding(padding: const EdgeInsets.all(12),
          child: Row(children: [
            Expanded(child: TextField(controller: _composer, enabled: !_busy,
              minLines: 1, maxLines: 5, decoration: const InputDecoration(
                hintText: 'Message BACY 10', border: OutlineInputBorder()),
            )),
            IconButton(onPressed: _busy ? null : _send,
              icon: const Icon(Icons.send), tooltip: 'Send'),
          ])),
      ])),
    );
  }
}
