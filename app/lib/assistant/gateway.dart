import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show ChangeNotifier, kReleaseMode;
import 'package:http/http.dart' as http;

enum AiProblem {
  invalidHints('Choose one or more distinct words from the list.'),
  offline('You appear to be offline. Nothing changed.'),
  notConnected('The assistant isn’t connected.'),
  limitReached('The assistant has reached its limit for now.'),
  noAnswer('No answer came back. Your message may have been received.'),
  invalidAnswer('The answer didn’t pass our checks, so it was ignored.'),
  paused('The gateway isn’t taking requests right now.'),
  codeShape('That isn’t an access code. It has seven groups of four letters and digits.'),
  codeRefused('The gateway didn’t accept the access code. It may have expired or been removed.'),
  codeNotSaved('This device couldn’t store the code safely, so it isn’t connected.'),
  codeUnreadable('The saved access code couldn’t be read. Disconnect and enter it again.'),
  codeStuck('The access code couldn’t be removed from this device. Try again.');

  const AiProblem(this.text);
  final String text;
}

/// Where the access code is kept.
abstract interface class CodeStore {
  Future<String?> read();
  Future<void> write(String code);
  Future<void> delete();
}

/// Forgets the code when the page closes. For the browser demo.
class MemoryCodeStore implements CodeStore {
  String? _code;
  @override
  Future<String?> read() async => _code;
  @override
  Future<void> write(String code) async => _code = code;
  @override
  Future<void> delete() async => _code = null;
}

/// The one way to reach the PaisaPilot gateway.
///
/// The address is fixed when the app is built and can't be changed in it. A person connects with
/// an access code, and nothing can be sent without one. Each call makes one request, never
/// follows a redirect and never retries. Nothing here runs by itself.
class AssistantConnection extends ChangeNotifier {
  /// Throws [ArgumentError] unless [address] is https with nothing after the host. While
  /// developing, this computer may also be used without https.
  AssistantConnection({
    required this._address,
    required this._newClient,
    required this._store,
    bool allowLocal = !kReleaseMode,
  }) {
    final local = allowLocal && const {'localhost', '127.0.0.1'}.contains(_address.host);
    if (!RegExp(r'^[a-z0-9.-]+$').hasMatch(_address.host) ||
        !(_address.scheme == 'https' || local && _address.scheme == 'http') ||
        _address.userInfo.isNotEmpty ||
        !const {'', '/'}.contains(_address.path) ||
        _address.hasQuery ||
        _address.hasFragment) {
      throw ArgumentError('The gateway must be an https address with nothing after the host.');
    }
  }

  final Uri _address;
  final http.Client Function() _newClient;
  final CodeStore _store;

  /// A free host that has gone to sleep takes about a minute to answer.
  static const checkTimeout = Duration(seconds: 75);

  static final _shape = RegExp(r'^[2-9a-km-np-z]{4}(-[2-9a-km-np-z]{4}){6}$');

  http.Client? _client;
  String? _code;

  /// Changes whenever the connection ends, so late answers can be told apart.
  Object get session => _session;
  var _session = Object();

  String get host => _address.host;
  bool get hasCode => _code != null;

  /// What went wrong last time, or null.
  AiProblem? get problem => _problem;
  AiProblem? _problem;

  /// The gateway has accepted the code since the app opened.
  bool get answered => _answered;
  var _answered = false;

  /// Reads the saved code. Sends nothing.
  Future<void> load() async {
    _end();
    final session = _session;
    AiProblem? problem;
    String? saved;
    try {
      saved = await _store.read();
    } on Object {
      problem = AiProblem.codeUnreadable;
    }
    if (!identical(session, _session)) return;
    if (saved != null && _shape.hasMatch(saved)) {
      _code = saved;
      _client = _newClient();
    }
    _problem = problem;
    notifyListeners();
  }

  /// Sends the typed code to the gateway once, to check it, and keeps it only if it works.
  /// Returns what went wrong, or null.
  Future<AiProblem?> connect(String typed) async {
    if (hasCode) throw StateError('Disconnect first.');
    final code = typed.trim().toLowerCase();
    if (!_shape.hasMatch(code)) return AiProblem.codeShape;
    _end();
    final session = _session;
    final client = _client = _newClient();
    var problem = await _check(client, code);
    if (!identical(session, _session)) return AiProblem.notConnected;
    if (problem == null) {
      try {
        await _store.write(code);
      } on Object {
        problem = AiProblem.codeNotSaved;
      }
      if (!identical(session, _session)) {
        // It was disconnected while the code was being saved.
        await _store.delete();
        return AiProblem.notConnected;
      }
    }
    if (problem == null) {
      _code = code;
      _answered = true;
    } else {
      _end();
    }
    _problem = problem;
    notifyListeners();
    return problem;
  }

  /// Asks the gateway whether the saved code still works. Only when a person asks for it.
  Future<AiProblem?> check() async {
    final (client, code, session) = (_client, _code, _session);
    if (client == null || code == null) return AiProblem.notConnected;
    final problem = await _check(client, code);
    if (!identical(session, _session)) return AiProblem.notConnected;
    _record(problem);
    return problem;
  }

  /// Ends the connection at once, including any request still waiting. The saved code stays.
  void release() {
    _end();
    notifyListeners();
  }

  /// Ends the connection and deletes the code. Throws if it couldn't be deleted.
  Future<void> disconnect() async {
    release();
    try {
      await _store.delete();
    } on Object {
      _problem = AiProblem.codeStuck;
      notifyListeners();
      rethrow;
    }
  }

  /// Sends [body] exactly as it is. [read] checks the answer and returns null to refuse it.
  Future<T> post<T extends Object>(
    String path,
    String body, {
    required Duration timeout,
    required T? Function(Object? answer) read,
    required T Function(AiProblem problem) failed,
  }) async {
    final (client, code, session) = (_client, _code, _session);
    if (client == null || code == null) return failed(AiProblem.notConnected);
    final request = http.Request('POST', _address.resolve(path))
      ..headers['content-type'] = 'application/json'
      ..bodyBytes = utf8.encode(body);
    final (answer, problem) = await _send(client, code, request, timeout, read);
    if (identical(session, _session)) {
      // A bad answer from the model says nothing about the connection.
      _record(problem == AiProblem.invalidAnswer ? null : problem);
    }
    return answer ?? failed(problem!);
  }

  Future<AiProblem?> _check(http.Client client, String code) async {
    final (_, problem) = await _send<bool>(
      client,
      code,
      http.Request('GET', _address.resolve('/v1/status')),
      checkTimeout,
      (answer) => switch (answer) {
        {'assistant': 'ready'} => true,
        _ => null,
      },
    );
    return problem;
  }

  void _record(AiProblem? problem) {
    _problem = problem;
    _answered = problem == null;
    notifyListeners();
  }

  void _end() {
    _session = Object();
    _client?.close();
    _client = null;
    _code = null;
    _problem = null;
    _answered = false;
  }

  /// Exactly one of the two results is null.
  static Future<(T?, AiProblem?)> _send<T extends Object>(
    http.Client client,
    String code,
    http.Request request,
    Duration timeout,
    T? Function(Object? answer) read,
  ) async {
    request
      ..followRedirects = false
      ..headers['authorization'] = 'Bearer $code';
    try {
      final response = await client.send(request).then(http.Response.fromStream).timeout(timeout);
      // JSON is always UTF-8, whatever the headers say.
      final Object? answer = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode != 200) return (null, _problemIn(answer));
      final result = read(answer);
      return (result, result == null ? AiProblem.invalidAnswer : null);
    } on TimeoutException {
      return (null, AiProblem.noAnswer);
    } on http.ClientException {
      return (null, AiProblem.offline);
    } on FormatException {
      return (null, AiProblem.invalidAnswer);
    } on Object {
      // Such as a certificate that can't be trusted, which package:http doesn't wrap.
      return (null, AiProblem.noAnswer);
    }
  }

  static AiProblem _problemIn(Object? body) => switch (body) {
    {'error': 'unauthorised' || 'not_allowed'} => AiProblem.codeRefused,
    {'error': 'ai_disabled' || 'ai_unavailable' || 'invalid_request'} => AiProblem.notConnected,
    {'error': 'credits_exhausted' || 'rate_limited' || 'budget_reached' || 'busy'} =>
      AiProblem.limitReached,
    {'error': 'quota_unavailable'} => AiProblem.paused,
    {'error': 'invalid_model_output'} => AiProblem.invalidAnswer,
    _ => AiProblem.noAnswer,
  };
}
