import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:internet_connection_checker_plus/internet_connection_checker_plus.dart';

class ConnectivityProvider extends ChangeNotifier {
  ConnectivityProvider({InternetConnection? connection})
    : _connection = connection ?? InternetConnection() {
    _listenForChanges();
    checkNow();
  }

  final InternetConnection _connection;
  StreamSubscription<InternetStatus>? _subscription;
  Timer? _noticeTimer;

  bool? _hasInternet;
  bool _showReconnectedNotice = false;

  bool? get hasInternet => _hasInternet;
  bool get showReconnectedNotice => _showReconnectedNotice;

  void _listenForChanges() {
    _subscription = _connection.onStatusChange.listen(
      _updateStatus,
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('Internet status monitoring failed: $error');
        _updateStatus(InternetStatus.disconnected);
      },
    );
  }

  void _updateStatus(InternetStatus status) {
    final bool connected = status == InternetStatus.connected;
    final bool wasDisconnected = _hasInternet == false;
    _hasInternet = connected;

    if (connected && wasDisconnected) {
      _showReconnectedNotice = true;
      _noticeTimer?.cancel();
      _noticeTimer = Timer(const Duration(seconds: 4), () {
        _showReconnectedNotice = false;
        notifyListeners();
      });
    } else if (!connected) {
      _showReconnectedNotice = false;
      _noticeTimer?.cancel();
    }

    notifyListeners();
  }

  Future<void> checkNow() async {
    try {
      final bool connected = await _connection.hasInternetAccess;
      _updateStatus(
        connected ? InternetStatus.connected : InternetStatus.disconnected,
      );
    } catch (error) {
      debugPrint('Could not check internet access: $error');
      _updateStatus(InternetStatus.disconnected);
    }
  }

  @override
  void dispose() {
    _noticeTimer?.cancel();
    _subscription?.cancel();
    super.dispose();
  }
}
