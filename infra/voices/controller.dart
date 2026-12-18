  String? voiceNotice;

  Future<void> acceptVoice(String chosen, String message) async {
    if (!voiceIndex.containsKey(chosen)) throw StateError('Unknown voice');
    await BacyProviderSettings.save('voice_profile',chosen);
    selectedVoice=chosen;
    voiceNotice=message;
    if (!_hasCleanedUp) notifyListeners();
  }

  Future<String> libraryRequest(String action, String key) async {
    final who=room.agentParticipant?.identity;
    if (session.connectionState != sdk.ConnectionState.connected || who==null) {
      return 'Connect to a call first.';
    }
    try {
      final raw=await room.localParticipant!.performRpc(sdk.PerformRpcParams(destinationIdentity:who,
        method:'bacy10.library',payload:jsonEncode({'action':action,'key':key}),
        responseTimeoutMs:const Duration(seconds:18)));
      final reply=jsonDecode(raw) as Map;
      return reply['message']?.toString() ?? 'Voice request unconfirmed.';
    } catch (_) {
      return 'Voice request unconfirmed. Check your current selection.';
    }
  }

  Future<String> chooseLibraryVoice(String chosen) async {
    if (!voiceIndex.containsKey(chosen) || _changingVoice) return 'Voice unavailable.';
    if (chosen==selectedVoice) return 'Already selected.';
    if (chosen=='voice2' || chosen=='voice3' || selectedVoice=='voice3' || selectedVoice=='voice2') {
      await switchVoice(chosen);
      return selectedVoice==chosen ? 'Voice saved. Reconnecting…' : (connectionError ?? 'Voice unchanged.');
    }
    if (session.connectionState != sdk.ConnectionState.connected) {
      await acceptVoice(chosen,'Saved for the next call.');
      return 'Saved for the next call.';
    }
    _changingVoice=true;
    try {
      return await libraryRequest('select',chosen);
    } finally {
      _changingVoice=false;
    }
  }
  void dismissVoiceNotice() {
    voiceNotice=null;
    if(!_hasCleanedUp)notifyListeners();
  }
