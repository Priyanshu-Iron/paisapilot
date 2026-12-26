import 'dart:async';
import 'dart:convert';
import 'dart:io' show HandshakeException;

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/assistant/classify_client.dart';
import 'package:paisapilot/assistant/gateway.dart';
import 'package:paisapilot/assistant/strategy_client.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/entry.dart';

import '../connected.dart';
import '../shared.dart';

/// Closes like a real client: a request that is still waiting fails.
class ClosingClient extends http.BaseClient {
  ClosingClient(this._reply);
  final Future<http.Response> Function(http.Request) _reply;
  final _closed = Completer<http.Response>();
  var isClosed = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final response = await Future.any([_reply(request as http.Request), _closed.future]);
    return http.StreamedResponse(Stream.value(response.bodyBytes), response.statusCode);
  }

  @override
  void close() {
    if (isClosed) return;
    isClosed = true;
    _closed.future.ignore();
    _closed.completeError(http.ClientException('closed'));
  }
}

http.Response ready() => http.Response('{"assistant":"ready"}', 200);
http.Response refusal(String code, int status) => http.Response('{"error":"$code"}', status);

void main() {
  late List<http.Request> sent;
  late FakeCodeStore saved;
  late Future<http.Response> Function(http.Request) reply;
  late List<ClosingClient> clients;

  AssistantConnection make() => AssistantConnection(
    address: Uri.parse('https://gateway.example'),
    store: saved,
    newClient: () {
      final client = ClosingClient((request) {
        sent.add(request);
        return reply(request);
      });
      clients.add(client);
      return client;
    },
  );

  setUp(() {
    sent = [];
    clients = [];
    saved = FakeCodeStore();
    reply = (_) async => ready();
  });

  group('the gateway address', () {
    AssistantConnection at(String address, {required bool release}) => AssistantConnection(
      address: Uri.parse(address),
      newClient: () => throw StateError('no request expected'),
      store: saved,
      allowLocal: !release,
    );

    test('must be https in a release, even on this device', () {
      expect(at('https://gateway.example', release: true).host, 'gateway.example');
      for (final address in [
        'http://gateway.example',
        'http://localhost:8000',
        'http://127.0.0.1:8000',
        'ftp://gateway.example',
        'gateway.example',
        '',
      ]) {
        expect(() => at(address, release: true), throwsArgumentError, reason: address);
      }
    });

    test('may be this computer while developing, and nowhere else without https', () {
      at('http://localhost:8000', release: false);
      at('http://127.0.0.1:8000', release: false);
      for (final address in ['http://10.0.0.5:8000', 'http://localhost.example', 'http://[::1]']) {
        expect(() => at(address, release: false), throwsArgumentError, reason: address);
      }
    });

    test('has no room for a password, a path or a query', () {
      for (final address in [
        'https://user:pass@gateway.example',
        'https://gateway.example/other',
        'https://gateway.example?next=x',
        'https://gateway.example#x',
      ]) {
        expect(() => at(address, release: false), throwsArgumentError, reason: address);
      }
    });
  });

  group('connecting', () {
    test('opening the app sends nothing, with or without a saved code', () async {
      await make().load();
      saved.code = accessCode;
      final connection = make();
      await connection.load();
      expect(connection.hasCode, isTrue);
      expect(connection.answered, isFalse, reason: 'not checked yet');
      expect(sent, isEmpty);
    });

    test('checks the code once, sends nothing else, then saves it', () async {
      final connection = make();
      await connection.load();
      expect(await connection.connect(' ${accessCode.toUpperCase()}\n'), isNull);
      expect(sent.single.method, 'GET');
      expect(sent.single.url.toString(), 'https://gateway.example/v1/status');
      expect(sent.single.headers, {'authorization': 'Bearer $accessCode'});
      expect(sent.single.body, isEmpty);
      expect(sent.single.followRedirects, isFalse);
      expect(saved.code, accessCode);
      expect((connection.hasCode, connection.answered), (true, true));
    });

    test('something that isn’t an access code never leaves the device', () async {
      final connection = make();
      for (final typed in ['', '1234', 'hunter2 hunter2', '482913', '$accessCode-2222', 'é' * 34]) {
        expect(await connection.connect(typed), AiProblem.codeShape, reason: typed);
      }
      expect(sent, isEmpty);
      expect(saved.code, isNull);
    });

    final failures = <String, (Future<http.Response> Function(http.Request), AiProblem)>{
      'a wrong code': ((_) async => refusal('unauthorised', 401), AiProblem.codeRefused),
      'no network': ((_) async => throw http.ClientException('x'), AiProblem.offline),
      'a gateway without Sarvam': (
        (_) async => refusal('ai_disabled', 503),
        AiProblem.notConnected,
      ),
      'a missing budget': ((_) async => refusal('quota_unavailable', 503), AiProblem.paused),
      'a spent budget': ((_) async => refusal('budget_reached', 429), AiProblem.limitReached),
      'a redirect': (
        (_) async => http.Response('', 302, headers: {'location': 'https://elsewhere.example'}),
        AiProblem.noAnswer,
      ),
      'a certificate it can’t trust': (
        (_) async => throw const HandshakeException('bad certificate'),
        AiProblem.noAnswer,
      ),
      'a login page': ((_) async => http.Response('<html>', 200), AiProblem.invalidAnswer),
      'another service': ((_) async => http.Response('{"ok":true}', 200), AiProblem.invalidAnswer),
    };
    failures.forEach((name, failure) {
      test('$name leaves it unconnected and nothing saved', () async {
        reply = failure.$1;
        final connection = make();
        expect(await connection.connect(accessCode), failure.$2);
        expect(connection.problem, failure.$2);
        expect(connection.hasCode, isFalse);
        expect(saved.code, isNull);
        expect(sent, hasLength(1), reason: 'never retried');
        expect(clients.single.isClosed, isTrue);
      });
    });

    test('a code that can’t be stored safely isn’t used', () async {
      saved.failWrite = true;
      final connection = make();
      expect(await connection.connect(accessCode), AiProblem.codeNotSaved);
      expect(connection.hasCode, isFalse);
    });

    test('a saved code that can’t be read is reported, and nothing is sent', () async {
      saved
        ..code = accessCode
        ..failRead = true;
      final connection = make();
      await connection.load();
      expect((connection.hasCode, connection.problem), (false, AiProblem.codeUnreadable));
      expect(sent, isEmpty);
    });

    test(
      'cancelling while the code is being stored takes it back out, or says it is stuck',
      () async {
        for (final stuck in [false, true]) {
          final slow = SlowCodeStore()..failDelete = stuck;
          saved = slow;
          final connection = make();
          final connecting = connection.connect(accessCode);
          await slow.writing;
          connection.release();
          slow.finish();
          expect(await connecting, AiProblem.notConnected);
          expect(connection.hasCode, isFalse);
          expect(saved.code, stuck ? accessCode : null);
          expect(connection.problem, stuck ? AiProblem.codeStuck : null);
        }
      },
    );

    test('disconnecting during the check saves nothing', () async {
      final answer = Completer<http.Response>();
      reply = (_) => answer.future;
      final connection = make();
      final connecting = connection.connect(accessCode);
      await Future<void>.delayed(Duration.zero);
      await connection.disconnect();
      answer.complete(ready());
      expect(await connecting, isNotNull);
      expect(connection.hasCode, isFalse);
      expect(saved.code, isNull);
    });
  });

  group('disconnecting', () {
    late AssistantConnection connection;
    Future<AiProblem?> ask() => connection.post<AiProblem>(
      '/v1/classify',
      '{}',
      timeout: const Duration(seconds: 5),
      read: (_) => null,
      failed: (problem) => problem,
    );
    setUp(() async {
      saved.code = accessCode;
      connection = make();
      await connection.load();
    });

    test('deletes the code and stops a request that is still waiting', () async {
      reply = (_) => Completer<http.Response>().future;
      final waiting = ask();
      await Future<void>.delayed(Duration.zero);
      expect(sent, hasLength(1));
      await connection.disconnect();
      expect(await waiting, isNotNull);
      expect(clients.single.isClosed, isTrue);
      expect(saved.code, isNull);
      expect(connection.hasCode, isFalse);
    });

    test('nothing can be sent afterwards, or after a restart', () async {
      await connection.disconnect();
      expect(await ask(), AiProblem.notConnected);
      expect(await connection.check(), AiProblem.notConnected);
      connection = make();
      await connection.load();
      expect(await ask(), AiProblem.notConnected);
      expect(sent, isEmpty);
    });

    test('says so if the code can’t be deleted, and can be tried again', () async {
      saved.failDelete = true;
      await expectLater(connection.disconnect(), throwsException);
      expect((connection.hasCode, connection.problem), (false, AiProblem.codeStuck));
      saved.failDelete = false;
      await connection.disconnect();
      expect((saved.code, connection.problem), (null, null));
    });
  });

  group('with a ledger', () {
    late MemoryLedgerStore ledger;
    late AssistantConnection connection;
    late LedgerController controller;
    final question = strategies.question(
      situation: 'cafe_visits',
      obstacle: 'habit',
      priority: 'keep_enjoying',
    )!;

    Future<void> open() async {
      connection = make();
      controller = LedgerController(
        store: ledger,
        hints: hints,
        strategies: strategies,
        clock: () => DateTime.parse(canonicalWeek['now'] as String),
        newId: () => 'x',
        assistant: connection,
      );
      await controller.load();
    }

    setUp(() async {
      ledger = MemoryLedgerStore(
        LedgerData(entries: maps(canonicalWeek['entries']).map(Entry.fromJson).toList()),
      );
      await open();
    });

    test('connecting leaves the assistant off until it is switched on', () async {
      expect(await controller.connectAssistant(accessCode), isNull);
      expect(controller.hasAssistant, isTrue);
      expect(controller.data.aiEnabled, isFalse);
      expect(controller.previewStrategy(question), isNull);
      await controller.setAiEnabled(true);
      expect(controller.previewStrategy(question), isNotNull);
      expect(sent, hasLength(1), reason: 'only the check. Switching on sends nothing');
    });

    test('an old switch position doesn’t carry over to a new connection', () async {
      await controller.setAiEnabled(true);
      expect(await controller.connectAssistant(accessCode), isNull);
      expect(controller.data.aiEnabled, isFalse);
    });

    test('cancelling before the check starts sends and saves nothing', () async {
      await controller.setAiEnabled(true);
      final connecting = controller.connectAssistant(accessCode);
      connection.release();
      expect(await connecting, AiProblem.notConnected);
      expect(sent, isEmpty);
      expect((saved.code, controller.hasAssistant), (null, false));
    });

    test('while it is off, neither question can reach the network', () async {
      await controller.connectAssistant(accessCode);
      sent.clear();
      await controller.addExpense(
        merchant: 'Sri Print Point',
        amountPaise: 12000,
        at: DateTime(2026),
      );
      expect(controller.previewFor('x', const ['print']), isNull);
      expect(controller.previewStrategy(question), isNull);
      await controller.setAiEnabled(true);
      final word = controller.previewFor('x', const ['print'])!;
      final plan = controller.previewStrategy(question)!;
      await controller.setAiEnabled(false);
      await expectLater(controller.send(word), throwsStateError);
      await expectLater(controller.sendStrategy(plan), throwsStateError);
      expect(sent, isEmpty);
    });

    test('an approved request carries the exact preview and the code, and no more', () async {
      await controller.connectAssistant(accessCode);
      await controller.setAiEnabled(true);
      sent.clear();
      reply = (_) async =>
          http.Response(jsonEncode(maps(strategyContract['valid_results']).first['body']), 200);
      final preview = controller.previewStrategy(question)!;
      expect(await controller.sendStrategy(preview), isA<StrategyAnswer>());
      expect(sent.single.body, preview.body);
      expect(sent.single.headers, {
        'content-type': 'application/json',
        'authorization': 'Bearer $accessCode',
      });
      await expectLater(controller.sendStrategy(preview), throwsStateError);
      expect(sent, hasLength(1));
    });

    test('disconnecting ends approvals and drops an answer on its way', () async {
      await controller.connectAssistant(accessCode);
      await controller.setAiEnabled(true);
      final held = controller.previewStrategy(question)!;
      final flying = controller.previewStrategy(question)!;
      reply = (_) => Completer<http.Response>().future;
      sent.clear();
      final outcome = controller.sendStrategy(flying);
      await Future<void>.delayed(Duration.zero);
      await controller.disconnectAssistant();
      expect(await outcome, isA<StrategyStale>());
      await expectLater(controller.sendStrategy(held), throwsStateError);
      expect(controller.data.aiEnabled, isFalse);
      expect((await ledger.load()).aiEnabled, isFalse);
      expect(saved.code, isNull);
      expect(sent, hasLength(1));
      await open();
      expect(controller.hasAssistant, isFalse);
    });

    test('a code the gateway stops accepting is shown as a problem', () async {
      await controller.connectAssistant(accessCode);
      await controller.setAiEnabled(true);
      reply = (_) async => refusal('unauthorised', 401);
      final outcome = await controller.sendStrategy(controller.previewStrategy(question)!);
      expect((outcome as StrategyFailed).problem, AiProblem.codeRefused);
      expect(connection.problem, AiProblem.codeRefused);
      reply = (_) async => ready();
      expect(await connection.check(), isNull);
      expect((connection.problem, connection.answered), (null, true));
      // The host's own error page isn't the gateway answering.
      reply = (_) async => http.Response('<html>', 502);
      await controller.sendStrategy(controller.previewStrategy(question)!);
      expect((connection.problem, connection.answered), (AiProblem.noAnswer, false));
    });

    test('erasing everything deletes the code too', () async {
      await controller.connectAssistant(accessCode);
      await controller.setAiEnabled(true);
      await controller.eraseAll();
      expect(saved.code, isNull);
      expect((controller.hasAssistant, controller.data.aiEnabled), (false, false));
    });

    test('an erase that fails has still deleted the code', () async {
      await controller.connectAssistant(accessCode);
      await expectLater(
        controller.eraseAll(clearCapture: () async => throw Exception('busy')),
        throwsException,
      );
      expect((saved.code, controller.hasAssistant), (null, false));
    });

    test('the code is never written to the ledger', () async {
      await controller.connectAssistant(accessCode);
      await controller.setAiEnabled(true);
      expect(jsonEncode((await ledger.load()).toJson()), isNot(contains(accessCode)));
    });
  });

  test('a build without a gateway can’t connect at all', () async {
    final controller = LedgerController(
      store: MemoryLedgerStore(),
      hints: hints,
      strategies: strategies,
      clock: DateTime.now,
      newId: () => 'x',
    );
    await controller.load();
    await controller.setAiEnabled(true);
    expect(controller.hasAssistant, isFalse);
    expect(controller.assistantConsent, isNull);
  });

  test('clients refuse without a code before any request', () async {
    final outcome = await ClassifyClient(
      connection(MockClient((_) async => throw StateError('sent')), store: FakeCodeStore()),
      catalog: hints,
    ).classify(const ['print']);
    expect((outcome as AiFailed).problem, AiProblem.notConnected);
  });
}
