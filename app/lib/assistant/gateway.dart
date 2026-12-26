import 'dart:async';

import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:http/http.dart' as http;

import '../domain/media.dart';
import 'connection.dart';

export 'connection.dart';

/// The one way to reach the PaisaPilot gateway.
///
/// The address is fixed when the app is built and can't be changed in it. A person connects with
/// an access code or, in a build that offers one, a free trial.
class AssistantConnection extends Connection {
  /// Throws [ArgumentError] unless [address] is https with nothing after the host. While
  /// developing, this computer may also be used without https.
  AssistantConnection({
    required this._address,
    required http.Client Function() newClient,
    required CodeStore store,
    this.offersTrial = false,
    bool allowLocal = !kReleaseMode,
  }) : super(newClient, store) {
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

  /// Whether this build lets a person ask the gateway for a free trial.
  final bool offersTrial;

  /// A free host that has gone to sleep takes about a minute to answer.
  static const checkTimeout = Duration(seconds: 75);

  /// What a trial starts with. The gateway decides, and says what is left with each answer.
  static const trialRequests = 10;

  static const _trialPrefix = 'trial-';
  static const _code = r'[2-9a-km-np-z]{4}(-[2-9a-km-np-z]{4}){6}';
  static final _codeShape = RegExp('^$_code\$');
  static final _trialShape = RegExp('^$_trialPrefix$_code\$');

  /// Whether [text] is meant for a gateway, so that it is never sent anywhere else.
  static bool belongsHere(String text) =>
      _codeShape.hasMatch(text.toLowerCase()) || _trialShape.hasMatch(text.toLowerCase());

  String get host => _address.host;
  bool get hasCode => hasSecret;
  bool get isTrial => secret?.startsWith(_trialPrefix) ?? false;

  /// Lowest remaining count the gateway has reported this session. Null until it has said so.
  int? get trialLeft => isTrial ? _left : null;
  int? _left;

  /// Whether the gateway said, when it was last woken, that anyone may ask about its samples.
  bool get samplesOpen => _samplesOpen;
  var _samplesOpen = false;

  /// Nothing more can be asked with this trial.
  bool get trialOver => isTrial && (_left == 0 || problem == AiProblem.trialEnded);

  @override
  get storeProblems => (
    unreadable: AiProblem.codeUnreadable,
    notSaved: AiProblem.codeNotSaved,
    stuck: AiProblem.codeStuck,
  );

  @override
  bool isSecret(String text) => _codeShape.hasMatch(text) || _trialShape.hasMatch(text);

  /// Sends the typed code to the gateway once, to check it, and keeps it only if it works.
  /// Returns what went wrong, or null.
  Future<AiProblem?> connect(String typed) async {
    if (hasCode) throw StateError('Disconnect first.');
    final code = typed.trim().toLowerCase();
    if (!_codeShape.hasMatch(code)) return AiProblem.codeShape;
    final client = begin();
    final started = session;
    var problem = await _check(client, code);
    if (!identical(started, session)) return AiProblem.notConnected;
    problem ??= await keep(code);
    if (!identical(started, session)) return AiProblem.notConnected;
    return settle(problem, answered: true);
  }

  /// Asks the gateway once for a free trial and keeps its token. The request says nothing about
  /// the person or the phone, and never reaches Sarvam.
  Future<AiProblem?> startTrial() async {
    if (hasCode) throw StateError('Disconnect first.');
    if (!offersTrial) return AiProblem.trialClosed;
    final client = begin();
    final started = session;
    var (trial, problem) = await Connection.sendOnce<(String, int)>(
      client,
      http.Request('POST', _address.resolve('/v1/trial'))
        ..headers['content-type'] = 'application/json'
        ..body = '{}',
      timeout: checkTimeout,
      read: (answer) => switch (answer) {
        {'token': final String token, 'left': final int left}
            when _trialShape.hasMatch(token) && left > 0 && left <= trialRequests =>
          (token, left),
        _ => null,
      },
      refusal: (_, body) => switch (body()) {
        {'error': 'unauthorised' || 'trials_gone'} => AiProblem.trialClosed,
        final other => _problemIn(other),
      },
    );
    if (!identical(started, session)) return AiProblem.notConnected;
    if (trial != null) {
      problem = await keep(trial.$1);
      if (!identical(started, session)) return AiProblem.notConnected;
      _left = trial.$2;
    }
    return settle(problem, answered: true);
  }

  /// Asks the gateway whether the saved code still works. Only when a person asks for it.
  Future<AiProblem?> check() async {
    final (client, code) = live ?? (null, null);
    if (client == null || code == null) return AiProblem.notConnected;
    final started = session;
    final problem = await _check(client, code);
    if (!identical(started, session)) return AiProblem.notConnected;
    _recordReply(problem);
    return problem;
  }

  /// Wakes a free host that has gone to sleep, and says whether it answered. The request carries no
  /// code and nothing about the person, and never reaches Sarvam. The host can answer 502 at once
  /// while it is still starting, so that is asked again until [checkTimeout].
  Future<bool> wake() async {
    const pause = Duration(seconds: 3);
    for (var waited = Duration.zero; ; waited += pause) {
      final client = spare();
      var starting = false;
      try {
        final (awake, _) = await Connection.sendOnce<bool>(
          client,
          http.Request('GET', _address.resolve('/health')),
          timeout: checkTimeout,
          read: (answer) {
            _samplesOpen = switch (answer) {
              {'samples': 'open'} => true,
              _ => false,
            };
            return true;
          },
          refusal: (status, _) {
            starting = status >= 500;
            return AiProblem.noAnswer;
          },
        );
        if (awake ?? false) return true;
      } finally {
        client.close();
      }
      if (!starting || waited + pause >= checkTimeout) return false;
      await Future<void>.delayed(pause);
    }
  }

  /// Asks about one of the gateway's own samples. It goes without a code, even if there is one,
  /// and says nothing about the connection.
  Future<T> askSample<T extends Object>(
    String path,
    String body, {
    required Duration timeout,
    required T? Function(Object? answer) read,
    required T Function(AiProblem problem) failed,
  }) async {
    final client = spare();
    try {
      final (answer, problem) = await Connection.sendOnce(
        client,
        http.Request('POST', _address.resolve('/v1/samples/$path'))
          ..headers['content-type'] = 'application/json'
          ..body = body,
        timeout: timeout,
        read: read,
        refusal: (_, body) => switch (body()) {
          // They were closed after the gateway was woken.
          {'error': 'unauthorised'} => AiProblem.paused,
          final other => _problemIn(other),
        },
      );
      return answer ?? failed(problem!);
    } finally {
      client.close();
    }
  }

  @override
  Future<T> post<T extends Object>(
    String path,
    String body, {
    required Duration timeout,
    required T? Function(Object? answer) read,
    required T Function(AiProblem problem) failed,
  }) => _ask(
    http.Request('POST', _address.resolve(path))
      ..headers['content-type'] = 'application/json'
      ..body = body,
    timeout,
    read,
    failed,
  );

  @override
  Future<T> postForm<T extends Object>(
    String path, {
    required Map<String, String> fields,
    required List<MediaFile> files,
    required Duration timeout,
    required T? Function(Object? answer) read,
    required T Function(AiProblem problem) failed,
  }) => _ask(Connection.form(_address.resolve(path), fields, files), timeout, read, failed);

  Future<T> _ask<T extends Object>(
    http.BaseRequest request,
    Duration timeout,
    T? Function(Object? answer) read,
    T Function(AiProblem problem) failed,
  ) async {
    final (client, code) = live ?? (null, null);
    if (client == null || code == null) return failed(AiProblem.notConnected);
    if (trialOver) return failed(_left == 0 ? AiProblem.trialUsed : AiProblem.trialEnded);
    final started = session;
    final (answer, problem) = await _send(client, code, request, timeout, read);
    if (identical(started, session)) {
      // A bad answer or file says nothing about the connection.
      _recordReply(
        problem == AiProblem.invalidAnswer || (problem?.aboutFile ?? false) ? null : problem,
      );
    }
    return answer ?? failed(problem!);
  }

  void _recordReply(AiProblem? reply) {
    if (isTrial) {
      // A refusal is definitive even if the count header is missing.
      if (reply == AiProblem.trialUsed) _left = 0;
      if (problem == AiProblem.trialEnded || problem == AiProblem.trialUsed) return;
    }
    record(reply);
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

  @override
  void end() {
    super.end();
    _left = null;
  }

  Future<(T?, AiProblem?)> _send<T extends Object>(
    http.Client client,
    String code,
    http.BaseRequest request,
    Duration timeout,
    T? Function(Object? answer) read,
  ) {
    final started = session;
    final trial = code.startsWith(_trialPrefix);
    return Connection.sendOnce(
      client,
      request..headers['authorization'] = 'Bearer $code',
      timeout: timeout,
      read: read,
      refusal: (_, body) => switch (body()) {
        // Such as after the gateway's records were lost.
        {'error': 'unauthorised'} when trial => AiProblem.trialEnded,
        final other => _problemIn(other),
      },
      onHeaders: (headers) {
        final left = int.tryParse(headers['x-trial-left'] ?? '');
        if (!trial || left == null || !identical(started, session)) return;
        _left = left.clamp(0, _left ?? trialRequests);
      },
    );
  }

  static AiProblem _problemIn(Object? body) => switch (body) {
    {'error': 'unauthorised' || 'not_allowed'} => AiProblem.codeRefused,
    {'error': 'ai_disabled' || 'ai_unavailable' || 'invalid_request'} => AiProblem.notConnected,
    {'error': 'credits_exhausted' || 'rate_limited' || 'budget_reached' || 'busy'} =>
      AiProblem.limitReached,
    {'error': 'samples_used'} => AiProblem.samplesUsed,
    {'error': 'quota_unavailable'} => AiProblem.paused,
    {'error': 'invalid_model_output'} => AiProblem.invalidAnswer,
    {'error': 'trial_used'} => AiProblem.trialUsed,
    {'error': 'trial_ended'} => AiProblem.trialEnded,
    {'error': 'locked_pdf'} => AiProblem.lockedPdf,
    {'error': 'too_large'} => AiProblem.tooLarge,
    {'error': 'too_many_pages'} => AiProblem.tooManyPages,
    {'error': 'unsupported_file'} => AiProblem.unsupportedFile,
    {'error': 'unreadable'} => AiProblem.unreadable,
    {'error': 'too_slow'} => AiProblem.tooSlow,
    _ => AiProblem.noAnswer,
  };
}
