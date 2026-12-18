from pathlib import Path
import sys
mobile=Path(sys.argv[1])
here=Path(__file__).parent
ctrl=mobile/"lib/controllers/app_ctrl.dart"
s=ctrl.read_text()
a=s.index('  Future<void> toggleScreenShare()')
b=s.index('  void toggleAgentScreenMode()',a)
s=s[:a]+(here/'share.dart').read_text()+s[b:]
def change(old,new):
    global s
    assert s.count(old)==1,old
    s=s.replace(old,new,1)
change("          case 'device':","""          case 'screen_share':
            message = await _shareRequest(command['mode']?.toString() ?? 'status');
            break;
          case 'device':""")
change('    session.addListener(_handleSessionChange);','''    _shareListener.on<sdk.LocalTrackUnpublishedEvent>((event) async {
      if (event.publication.source != sdk.TrackSource.screenShareVideo || _hasCleanedUp || _isPublishing) return;
      await _endProjection();
      await _dismissNumbers();
      if (!_isPublishing) _shareState(false);
    });
    session.addListener(_handleSessionChange);''')
change('    _hasCleanedUp = true;', '''    _hasCleanedUp = true;
    await _shareListener.dispose();
    await _stopShare();''')
change('    isUserCameEnabled = !isUserCameEnabled;','''    if (_isPublishing || _shareBusy) {
      connectionError = 'Stop screen sharing before opening the camera.';
      notifyListeners();
      return;
    }
    isUserCameEnabled = !isUserCameEnabled;''')
change('      if (isScreenshareEnabled) await toggleScreenShare();','      await _stopShare();')
change('      case sdk.ConnectionState.disconnected:', '''      case sdk.ConnectionState.disconnected:
        _cancelShare = true;
        isScreenshareEnabled = false;
        unawaited(_endProjection());
        unawaited(_dismissNumbers());''')
ctrl.write_text(s)
p=mobile/"lib/widgets/control_bar.dart"
s=p.read_text()
a=s.index('                  builder: (context, isSharing, child)')
b=s.index('                ),\n              ),',a)
s=s[:a]+'''                  builder: (context, isSharing, child) => Tooltip(
                    message: isSharing ? 'Stop screen sharing' : 'Share screen with BACY',
                    child: FloatingGlassButton(
                      sfIcon: sf.SFIcons.sf_arrow_up_square_fill,
                      iconColor: isSharing ? const Color(0xFFFF7969) : Colors.white,
                      isActive: isSharing,
                      onTap: () => context.read<AppCtrl>().toggleScreenShare(),
                    ),
                  ),
'''+s[b:]
p.write_text(s)
