import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../../shared/constants/app_config.dart';

class GroupApiException implements Exception {
  final String code;
  final String message;
  const GroupApiException(this.code, this.message);
  @override
  String toString() => message;
}

class CreatedSession {
  final String code;
  final String hostToken;
  final String joinUrl;
  const CreatedSession(this.code, this.hostToken, this.joinUrl);
}

class SessionInfo {
  final String code;
  final int members;
  final bool full;
  final String? nowPlaying;
  const SessionInfo(this.code, this.members, this.full, this.nowPlaying);
}

/// REST calls for Group Speaker: create a session and look one up.
class GroupApi {
  final Uri baseUri;
  final http.Client _http;

  GroupApi({Uri? baseUri, http.Client? client})
      : baseUri = baseUri ?? Uri.parse(AppConfig.current.baseUrl),
        _http = client ?? http.Client();

  Uri get socketUri => baseUri.replace(
        scheme: baseUri.scheme == 'https' ? 'wss' : 'ws',
        path: '${baseUri.path.replaceAll(RegExp(r'/$'), '')}/group/ws',
      );

  Uri _path(String p) =>
      baseUri.replace(path: '${baseUri.path.replaceAll(RegExp(r'/$'), '')}$p');

  Future<CreatedSession> create() async {
    final res = await _http
        .post(_path('/group/sessions'))
        .timeout(const Duration(seconds: 10));
    if (res.statusCode == 429) {
      throw const GroupApiException(
          'rate_limited', 'Too many sessions started. Try again in a minute.');
    }
    if (res.statusCode != 201) {
      throw GroupApiException(
          'server', 'Could not start a session (${res.statusCode}).');
    }
    final j = jsonDecode(res.body) as Map<String, dynamic>;
    return CreatedSession(
        j['code'] as String, j['hostToken'] as String, j['joinUrl'] as String);
  }

  Future<SessionInfo> lookup(String code) async {
    final res = await _http
        .get(_path('/group/sessions/$code'))
        .timeout(const Duration(seconds: 10));
    if (res.statusCode == 404 || res.statusCode == 400) {
      throw const GroupApiException(
          'not_found', 'No session with that code. Check it with the host.');
    }
    if (res.statusCode != 200) {
      throw GroupApiException(
          'server', 'Could not reach the session (${res.statusCode}).');
    }
    final j = jsonDecode(res.body) as Map<String, dynamic>;
    return SessionInfo(
      j['code'] as String,
      (j['members'] as num).toInt(),
      j['full'] as bool? ?? false,
      j['nowPlaying'] as String?,
    );
  }
}

/// One JSON message channel to the session hub.
abstract class GroupTransport {
  /// Opens the connection. The returned stream ends when it closes.
  Future<Stream<Map<String, dynamic>>> connect(Uri uri);
  void send(Map<String, dynamic> message);
  Future<void> close();
}

class WebSocketGroupTransport implements GroupTransport {
  WebSocketChannel? _channel;

  @override
  Future<Stream<Map<String, dynamic>>> connect(Uri uri) async {
    final channel = WebSocketChannel.connect(uri);
    await channel.ready.timeout(const Duration(seconds: 10));
    _channel = channel;
    return channel.stream
        .where((raw) => raw is String)
        .map((raw) => jsonDecode(raw as String))
        .where((j) => j is Map)
        .map((j) => Map<String, dynamic>.from(j as Map));
  }

  @override
  void send(Map<String, dynamic> message) {
    _channel?.sink.add(jsonEncode(message));
  }

  @override
  Future<void> close() async {
    final c = _channel;
    _channel = null;
    await c?.sink.close();
  }
}
