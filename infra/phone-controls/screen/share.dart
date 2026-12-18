  bool _shareBusy = false;
  bool _cancelShare = false;
  bool _projectionService = false;
  late final _shareListener = room.createListener();

  bool get _isPublishing => room.localParticipant?.isScreenShareEnabled() == true;

  void _shareState(bool enabled, [String? error]) {
    isScreenshareEnabled = enabled;
    if (!_hasCleanedUp) {
      connectionError = error;
      notifyListeners();
    }
  }

  Future<void> _endProjection() async {
    if (!_projectionService) return;
    _projectionService = false;
    try {
      await FlutterBackground.disableBackgroundExecution();
    } catch (_) {}
  }

  Future<void> _dismissNumbers() async {
    try {
      await const MethodChannel('bacy10/phone').invokeMethod<String>(
        'deviceAction', {'action':'target_hide'});
    } catch (_) {}
  }

  Future<void> _stopShare() async {
    _cancelShare = true;
    try {
      await room.localParticipant?.setScreenShareEnabled(false);
    } catch (_) {
      if (_isPublishing) {
        _shareState(true, 'Use the Android screen-sharing notification to stop sharing.');
        return;
      }
    } finally {
      await _dismissNumbers();
    }
    if (_isPublishing) {
      _shareState(true, 'Stop screen sharing using the Android notification.');
      return;
    }
    await _endProjection();
    _shareState(false);
  }

  Future<String> _shareRequest(String action) async {
    if (action == 'stop') {
      await _stopShare();
      return _isPublishing ? 'Use Android to stop sharing.' : 'Screen sharing stopped.';
    }
    if (action != 'start' && action != 'status') return 'Unknown sharing request.';
    if (_isPublishing) return 'The phone is publishing screen video.';
    if (_shareBusy) return 'Waiting for Android screen sharing approval.';
    if (action == 'status') return 'The phone is not publishing screen video.';
    if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return 'Bring BACY Voice 4.4 to the foreground and tap the share arrow to choose a screen.';
    }
    // Android approval may outlast the room RPC timeout. Never wait for it here.
    unawaited(toggleScreenShare());
    return 'Check the Android screen sharing prompt and choose what to share.';
  }

  Future<void> toggleScreenShare() async {
    if (_isPublishing || isScreenshareEnabled || _shareBusy) {
      await _stopShare();
      return;
    }
    final participant = room.localParticipant;
    if (session.connectionState != sdk.ConnectionState.connected || participant == null) {
      _shareState(false,'Connect the call before sharing your screen.');
      return;
    }
    _cancelShare = false;
    _shareBusy = true;
    bool cancelled() => _cancelShare || _hasCleanedUp ||
        session.connectionState != sdk.ConnectionState.connected ||
        room.localParticipant != participant;
    try {
      final allowed = await sdk.Hardware.instance.requestCapturePermission();
      if (cancelled()) return;
      if (!allowed) {
        _shareState(false,'Screen sharing cancelled.');
        return;
      }
      final configured = await FlutterBackground.initialize(
        androidConfig: const FlutterBackgroundAndroidConfig(
          notificationTitle: 'BACY screen sharing',
          notificationText: 'Your selected screen is shared. Use Android or BACY to stop.',
          shouldRequestBatteryOptimizationsOff: false,
        ),
      );
      if (cancelled()) return;
      if (!configured || !await FlutterBackground.enableBackgroundExecution()) {
        _shareState(false,'Android could not start the screen sharing service.');
        return;
      }
      _projectionService = true;
      if (cancelled()) return;
      if (participant.isCameraEnabled()) {
        await participant.setCameraEnabled(false);
        isUserCameEnabled = false;
      }
      if (cancelled()) return;
      final publication = await participant.setScreenShareEnabled(true, captureScreenAudio: false);
      if (cancelled() || publication == null || !_isPublishing) {
        await participant.setScreenShareEnabled(false);
        if (!cancelled()) _shareState(false,'No screen video was published. Tap Share to retry.');
        return;
      }
      _shareState(true);
    } catch (_) {
      if (!_isPublishing) {
        _shareState(false,'Could not share the screen. Open BACY and tap Share to retry.');
      } else {
        await _stopShare();
      }
    } finally {
      _shareBusy = false;
      if (!_isPublishing) await _endProjection();
    }
  }

