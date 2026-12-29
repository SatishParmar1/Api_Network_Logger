import 'dart:io';

/// OS error codes that mean the device has no usable network.
/// Linux/Android: 100, 101, 113. macOS/iOS: 50, 51, 65. Windows: 10050, 10051, 10065.
const Set<int> _offlineErrorCodes = {100, 101, 113, 50, 51, 65, 10050, 10051, 10065};

const List<String> _offlineMessages = [
  'failed host lookup',
  'network is unreachable',
  'network is down',
  'no route to host',
  'no address associated with hostname',
  'temporary failure in name resolution',
  'internet connection appears to be offline',
  'err_internet_disconnected',
  'err_name_not_resolved',
];

/// Whether [error] means the device itself is offline.
///
/// Timeouts, refused connections and connection resets are not included: they
/// also happen with a working connection when the server is slow or down.
bool isOfflineError(Object? error, {String? message}) {
  if (error is SocketException && _offlineErrorCodes.contains(error.osError?.errorCode)) {
    return true;
  }
  final text = '${error ?? ''} ${message ?? ''}'.toLowerCase();
  return _offlineMessages.any(text.contains);
}
