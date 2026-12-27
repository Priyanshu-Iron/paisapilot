import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show ChangeNotifier, protected;
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart' show MediaType;

import '../domain/media.dart';

enum AiProblem {
  invalidHints('Choose one or more distinct words from the list.'),
  offline('You appear to be offline. Nothing changed.'),
  notConnected('The assistant isn’t connected.'),
  limitReached('The assistant has reached its limit for now.'),
  samplesUsed('The samples have used up their live budget for now. The saved examples still work.'),
  noAnswer('No answer came back. Your message may have been received.'),
  invalidAnswer('The answer didn’t pass our checks, so it was ignored.'),
  paused('The gateway isn’t taking requests right now.'),
  codeShape('That isn’t an access code. It has seven groups of four letters and digits.'),
  codeRefused('The gateway didn’t accept the access code. It may have expired or been removed.'),
  codeNotSaved('This device couldn’t store the code safely, so it isn’t connected.'),
  codeUnreadable('The saved access code couldn’t be read. Disconnect and enter it again.'),
  codeStuck('The access code couldn’t be removed from this device. Try again.'),
  trialUsed('Your 10 free requests are used up.'),
  trialEnded('This free trial has ended.'),
  trialClosed('No free trials are available right now.'),
  keyShape('That doesn’t look like a Sarvam API key. Copy the whole key and paste it here.'),
  keyRefused('Sarvam didn’t accept your key. Check it in your Sarvam dashboard.'),
  noCredits('Your Sarvam account has no credits left.'),
  keyNotSaved('This device couldn’t store the key safely, so it wasn’t kept.'),
  keyUnreadable('The saved key couldn’t be read. Erase it and enter it again.'),
  keyStuck('The key couldn’t be erased from this device. Try again.'),
  lockedPdf('That PDF has a password. Save a copy without one and share that.'),
  tooLarge('Those files are too big. Each can be up to 5 MB, and 20 MB together.'),
  tooManyPages('That’s too many pages. Send up to 10 at a time.'),
  unsupportedFile(
    'That kind of file can’t be read. Use a PNG or JPEG image, a PDF, or a CSV or Excel file.',
  ),
  noTable(
    'We found no column for the day and the amount in that file. Download the statement again as '
    'CSV or Excel, or use the PDF.',
  ),
  oldExcel('That Excel file can’t be opened here. Save it as CSV, or as .xlsx without a password.'),
  unreadable('Sarvam couldn’t read that. Try a clearer screenshot, or type it in.'),
  tooSlow('The upload took too long. Try again on a faster connection.');

  const AiProblem(this.text);
  final String text;

  /// It was about what was sent, so the connection itself is fine.
  bool get aboutFile => switch (this) {
    lockedPdf ||
    tooLarge ||
    tooManyPages ||
    unsupportedFile ||
    noTable ||
    oldExcel ||
    unreadable => true,
    _ => false,
  };
}

/// Where one secret is kept: an access code, a trial token or a person's own key.
abstract interface class CodeStore {
  Future<String?> read();
  Future<void> write(String code);
  Future<void> delete();
}

/// Each slot has one store (a canonical const on device). Keep a cancelled write
/// and its cleanup together, even if a new connection opens the same slot.
extension OrderedStorage on CodeStore {
  static final _tails = Expando<Future<void>>();

  Future<T> inOrder<T>(Future<T> Function() action) {
    final result = (_tails[this] ?? Future<void>.value()).then((_) => action());
    // Only the caller receives the error. A failed operation must not block a retry.
    _tails[this] = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }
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

/// One way for an approved message to reach Sarvam, with the secret it needs.
///
/// Each approval is sent once, never follows a redirect and is never sent again. Nothing here runs by
/// itself, and nothing can be sent without the secret.
abstract class Connection extends ChangeNotifier {
  Connection(this._newClient, this._store);

  final http.Client Function() _newClient;
  final CodeStore _store;

  http.Client? _client;
  String? _secret;

  /// Changes whenever the connection ends, so late answers can be told apart.
  Object get session => _session;
  var _session = Object();

  bool get hasSecret => _secret != null;

  /// What went wrong last time, or null.
  AiProblem? get problem => _problem;
  AiProblem? _problem;

  /// The other side has accepted the secret since the app opened.
  bool get answered => _answered;
  var _answered = false;

  /// What to say when the secret can't be read, stored or deleted.
  @protected
  ({AiProblem unreadable, AiProblem notSaved, AiProblem stuck}) get storeProblems;

  @protected
  bool isSecret(String text);

  @protected
  String? get secret => _secret;

  /// The client and secret for a request, or null if there is nothing to send with.
  @protected
  (http.Client, String)? get live => switch ((_client, _secret)) {
    (final client?, final secret?) => (client, secret),
    _ => null,
  };

  /// Sends [body] exactly as it is. [read] checks the answer and returns null to refuse it.
  Future<T> post<T extends Object>(
    String path,
    String body, {
    required Duration timeout,
    required T? Function(Object? answer) read,
    required T Function(AiProblem problem) failed,
  });

  /// Sends [files] and [fields] as a form, to the gateway's [path] or its equivalent.
  Future<T> postForm<T extends Object>(
    String path, {
    required Map<String, String> fields,
    required List<MediaFile> files,
    required Duration timeout,
    required T? Function(Object? answer) read,
    required T Function(AiProblem problem) failed,
  });

  /// The files are numbered, because their own names never leave the phone.
  @protected
  static http.MultipartRequest form(Uri to, Map<String, String> fields, List<MediaFile> files) =>
      http.MultipartRequest('POST', to)
        ..fields.addAll(fields)
        ..files.addAll([
          for (final (i, file) in files.indexed)
            http.MultipartFile.fromBytes(
              'file',
              file.bytes,
              filename: '${i + 1}.${file.kind.name}',
              contentType: MediaType.parse(file.kind.mime),
            ),
        ]);

  /// Reads the saved secret. Sends nothing.
  Future<void> load() async {
    end();
    final session = _session;
    AiProblem? problem;
    String? saved;
    try {
      saved = await _store.inOrder(_store.read);
    } on Object {
      problem = storeProblems.unreadable;
    }
    if (!identical(session, _session)) return;
    if (saved != null && isSecret(saved)) {
      _secret = saved;
      _client = _newClient();
    }
    _problem = problem;
    notifyListeners();
  }

  /// Ends the connection at once, including any request still waiting. The saved secret stays.
  void release() {
    end();
    notifyListeners();
  }

  /// Ends the connection and deletes the secret. Throws if it couldn't be deleted.
  Future<void> disconnect() async {
    final deletion = _store.inOrder(_store.delete);
    release();
    final started = session;
    try {
      await deletion;
    } on Object {
      if (identical(started, session)) {
        _problem = storeProblems.stuck;
        notifyListeners();
      }
      rethrow;
    }
  }

  /// For a request that needs no secret and may outlive the connection. The caller closes it.
  @protected
  http.Client spare() => _newClient();

  /// Starts over with a new client that has no secret yet.
  @protected
  http.Client begin() {
    end();
    return _client = _newClient();
  }

  /// Stores [secret] and uses it from now on, unless the connection ended in the meantime.
  @protected
  Future<AiProblem?> keep(String secret) {
    final started = session;
    return _store.inOrder(() async {
      if (!identical(started, session)) return AiProblem.notConnected;
      AiProblem? problem;
      try {
        await _store.write(secret);
      } on Object {
        problem = storeProblems.notSaved;
      }
      if (!identical(started, session)) {
        // It was disconnected while the secret was being saved.
        try {
          await _store.delete();
        } on Object {
          // Still here, so say so, unless another attempt has already taken over.
          if (_client == null) {
            _problem = storeProblems.stuck;
            notifyListeners();
          }
        }
        return AiProblem.notConnected;
      }
      if (problem == null) _secret = secret;
      return problem;
    });
  }

  /// Ends the attempt that [begin] started if there is a [problem], and remembers it either way.
  @protected
  AiProblem? settle(AiProblem? problem, {bool answered = false}) {
    if (problem != null) end();
    _problem = problem;
    _answered = problem == null && answered;
    notifyListeners();
    return problem;
  }

  @protected
  void record(AiProblem? problem) {
    _problem = problem;
    _answered = problem == null;
    notifyListeners();
  }

  @protected
  void end() {
    _session = Object();
    _client?.close();
    _client = null;
    _secret = null;
    _problem = null;
    _answered = false;
  }

  /// The longest answer that is read. The largest expected one is a recording of up to 2 MB.
  static const maxAnswerBytes = 3000000;

  /// Makes [request] once. Exactly one of the two results is null.
  ///
  /// [refusal] names the problem in any answer that isn't a 200 or 201. Its second argument reads the
  /// body as JSON, or gives null if it is something else, such as a host's own error page.
  @protected
  static Future<(T?, AiProblem?)> sendOnce<T extends Object>(
    http.Client client,
    http.BaseRequest request, {
    required Duration timeout,
    required T? Function(Object? answer) read,
    required AiProblem Function(int status, Object? Function() body) refusal,
    void Function(Map<String, String> headers)? onHeaders,
  }) async {
    request.followRedirects = false;
    try {
      final (status, headers, bytes) = await client.send(request).then(_receive).timeout(timeout);
      onHeaders?.call(headers);
      // JSON is always UTF-8, whatever the headers say.
      Object? body() => jsonDecode(utf8.decode(bytes));
      if (status != 200 && status != 201) {
        return (
          null,
          refusal(status, () {
            try {
              return body();
            } on FormatException {
              return null;
            }
          }),
        );
      }
      final result = read(body());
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

  static Future<(int, Map<String, String>, List<int>)> _receive(http.StreamedResponse from) async {
    final bytes = <int>[];
    await for (final part in from.stream) {
      bytes.addAll(part);
      if (bytes.length > maxAnswerBytes) throw const FormatException('too long');
    }
    return (from.statusCode, from.headers, bytes);
  }
}
