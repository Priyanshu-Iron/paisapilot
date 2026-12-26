import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:paisapilot/app/ledger_controller.dart';
import 'package:paisapilot/assistant/gateway.dart';
import 'package:paisapilot/assistant/own_key.dart';
import 'package:paisapilot/assistant/strategy_client.dart';
import 'package:paisapilot/data/ledger_store.dart';
import 'package:paisapilot/domain/ai_route.dart';

import '../ai_doubles.dart';
import '../connected.dart';
import '../shared.dart';

/// Free trial, own key and offline, and moving between them.
void main() {
  late FakeInternet internet;
  late FakeCodeStore pass;
  late FakeCodeStore key;
  late MemoryLedgerStore ledger;
  late AssistantConnection gateway;
  late OwnKeyConnection ownKey;
  late LedgerController controller;
  final question = strategies.question(
    situation: 'cafe_visits',
    obstacle: 'habit',
    priority: 'keep_enjoying',
  )!;

  /// What a cold start does with whatever is stored.
  Future<void> open() async {
    gateway = internet.gateway(pass);
    ownKey = internet.ownKey(key);
    controller = LedgerController(
      store: ledger,
      hints: hints,
      strategies: strategies,
      clock: () => DateTime.parse('2026-12-26T12:00:00+05:30'),
      newId: () => 'typed',
      assistant: gateway,
      ownKey: ownKey,
    );
    await controller.load();
  }

  setUp(() async {
    internet = FakeInternet();
    pass = FakeCodeStore();
    key = FakeCodeStore();
    ledger = MemoryLedgerStore();
    await open();
  });

  Future<StrategyOutcome> ask() => controller.sendStrategy(controller.previewStrategy(question)!);

  test('starts offline, and nothing can be asked or sent', () async {
    expect(controller.offersAiChoice, isTrue);
    expect(controller.activeRoute, isNull);
    expect(controller.previewStrategy(question), isNull);
    await expectLater(controller.useRoute(AiRoute.gateway), throwsStateError);
    await expectLater(controller.useRoute(AiRoute.ownKey), throwsStateError);
    expect(controller.data.aiEnabled, isFalse);
    expect(internet.sent, isEmpty);
  });

  group('the free trial', () {
    test('asks for a pass once, and says nothing about the person', () async {
      expect(await controller.startTrial(), isNull);
      final request = internet.sent.single;
      expect(
        (request.method, request.url.toString()),
        ('POST', 'https://gateway.example/v1/trial'),
      );
      expect((request.body, request.followRedirects), ('{}', false));
      expect(request.headers, {'content-type': 'application/json'});
      expect(pass.code, trialToken);
      expect((controller.activeRoute, gateway.trialLeft), (AiRoute.gateway, 10));
    });

    test('gives ten answers, then nothing more is sent', () async {
      await controller.startTrial();
      internet.sent.clear();
      for (var left = 9; left >= 0; left--) {
        expect(await ask(), isA<StrategyAnswer>());
        expect(gateway.trialLeft, left);
      }
      expect((controller.trialOver, controller.canAskStrategy), (true, false));
      expect(((await ask()) as StrategyFailed).problem, AiProblem.trialUsed);
      expect(internet.sent, hasLength(10));
    });

    test('the gateway has the last word on what is left, also after a restart', () async {
      await controller.startTrial();
      internet.left = 0;
      await open();
      expect((controller.activeRoute, gateway.trialLeft), (AiRoute.gateway, null));
      expect(controller.trialOver, isFalse, reason: 'it doesn’t guess');
      internet.sent.clear();
      expect(((await ask()) as StrategyFailed).problem, AiProblem.trialUsed);
      expect((controller.trialOver, internet.sent.length), (true, 1));
      await ask();
      expect(internet.sent, hasLength(1));
    });

    test('reversed replies cannot increase the count or revive a spent trial', () async {
      await controller.startTrial();
      for (final remaining in [4, 0]) {
        final first = Completer<http.Response>();
        final started = Completer<void>();
        internet.instead = (_) {
          started.complete();
          return first.future;
        };
        final slow = ask();
        await started.future;
        internet.instead = null;
        internet.left = remaining + 1;
        expect(await ask(), isA<StrategyAnswer>());
        first.complete(http.Response(planJson, 200, headers: {'x-trial-left': '9'}));
        expect(await slow, isA<StrategyAnswer>());
        expect(gateway.trialLeft, remaining);
      }
      expect(controller.canAskStrategy, isFalse);
    });

    test('trial_used without a count survives a delayed status reply', () async {
      await controller.startTrial();
      final status = Completer<http.Response>();
      internet.instead = (request) => request.method == 'GET'
          ? status.future
          : Future.value(http.Response('{"error":"trial_used"}', 403));
      final checking = gateway.check();
      await ask();
      status.complete(internet.counted('{"assistant":"ready"}'));
      await checking;
      expect((gateway.problem, gateway.trialLeft), (AiProblem.trialUsed, 0));
      expect(controller.canAskStrategy, isFalse);
      internet.sent.clear();
      await ask();
      expect(internet.sent, isEmpty);
    });

    test('checking shows what is left without using any', () async {
      await controller.startTrial();
      internet.left = 4;
      await open();
      expect(await gateway.check(), isNull);
      expect((gateway.trialLeft, internet.left), (4, 4));
    });

    for (final (code, status) in [('trial_ended', 403), ('unauthorised', 401)]) {
      test('is over once the gateway says $code', () async {
        await controller.startTrial();
        internet.instead = (_) async => http.Response('{"error":"$code"}', status);
        expect(((await ask()) as StrategyFailed).problem, AiProblem.trialEnded);
        expect(controller.trialOver, isTrue);
        internet.sent.clear();
        await ask();
        expect(internet.sent, isEmpty);
      });
    }

    test('a spent shared budget isn’t the end of the trial', () async {
      await controller.startTrial();
      internet.instead = (_) async => internet.counted('{"error":"budget_reached"}', 429);
      expect(((await ask()) as StrategyFailed).problem, AiProblem.limitReached);
      expect((controller.trialOver, gateway.trialLeft), (false, 10));
    });

    test('when none are left the person stays offline, without another try', () async {
      internet.trialsLeft = 0;
      expect(await controller.startTrial(), AiProblem.trialClosed);
      expect((pass.code, controller.activeRoute), (null, null));
      expect(internet.sent, hasLength(1));
    });

    for (final answer in [
      '{"token":"$accessCode","left":10,"expires":"x"}',
      '{"token":"$trialToken","left":1000,"expires":"x"}',
      '{"token":"$trialToken"}',
      '<html>',
    ]) {
      test('ignores a pass that looks wrong: $answer', () async {
        final odd = AssistantConnection(
          address: Uri.parse('https://gateway.example'),
          newClient: () => _Always(answer),
          store: pass,
          offersTrial: true,
        );
        expect(await odd.startTrial(), AiProblem.invalidAnswer);
        expect((pass.code, odd.hasCode), (null, false));
      });
    }

    test('a build that doesn’t offer one never asks', () async {
      final plain = internet.gateway(pass, offersTrial: false);
      expect(await plain.startTrial(), AiProblem.trialClosed);
      expect(internet.sent, isEmpty);
    });
  });

  group('switching', () {
    test('a person’s own key works with no gateway or trial at all', () async {
      final alone = LedgerController(
        store: ledger,
        hints: hints,
        strategies: strategies,
        clock: DateTime.now,
        newId: () => 'x',
        ownKey: internet.ownKey(key),
      );
      await alone.load();
      expect(await alone.saveOwnKey(fakeKey), isNull);
      expect(internet.sent, isEmpty);
      expect(await alone.sendStrategy(alone.previewStrategy(question)!), isA<StrategyAnswer>());
      expect((internet.toSarvam.length, internet.toGateway.length), (1, 0));
    });

    test('each secret goes only to its own place', () async {
      await controller.startTrial();
      await ask();
      await controller.saveOwnKey(fakeKey);
      await ask();
      await controller.useRoute(AiRoute.gateway);
      await ask();
      expect((internet.toSarvam.length, internet.toGateway.length), (1, 3));
      String all(Iterable<http.Request> requests) =>
          requests.map((r) => '${r.url} ${r.headers} ${r.body}').join();
      expect(all(internet.toGateway), isNot(contains(fakeKey)));
      expect(all(internet.toSarvam), isNot(contains(accessCode)));
      expect(jsonEncode((await ledger.load()).toJson()), isNot(contains(fakeKey)));
      expect(jsonEncode((await ledger.load()).toJson()), isNot(contains(accessCode)));
    });

    test('moving between saved choices sends nothing and survives a restart', () async {
      await controller.startTrial();
      await controller.saveOwnKey(fakeKey);
      internet.sent.clear();
      await controller.useRoute(AiRoute.gateway);
      await controller.setAiEnabled(false);
      await controller.useRoute(AiRoute.ownKey);
      await open();
      expect(controller.activeRoute, AiRoute.ownKey);
      await controller.setAiEnabled(false);
      await open();
      expect((controller.activeRoute, key.code, pass.code), (null, fakeKey, trialToken));
      expect(internet.sent, isEmpty);
    });

    test('an approval for one route can’t be used on the other', () async {
      await controller.addExpense(
        merchant: 'Sri Print Point',
        amountPaise: 12000,
        at: DateTime(2026, 12, 26),
      );
      await controller.startTrial();
      final plan = controller.previewStrategy(question)!;
      final word = controller.previewFor('typed', const ['print'])!;
      internet.sent.clear();
      await controller.saveOwnKey(fakeKey);
      await expectLater(controller.sendStrategy(plan), throwsStateError);
      await expectLater(controller.send(word), throwsStateError);
      expect(internet.sent, isEmpty);
      expect(controller.previewFor('typed', const ['print']), isNotNull);
    });

    test('an answer that comes back after switching or going offline is dropped', () async {
      await controller.startTrial();
      await controller.saveOwnKey(fakeKey);
      for (final change in [
        () => controller.useRoute(AiRoute.gateway),
        () => controller.setAiEnabled(false),
      ]) {
        await controller.useRoute(AiRoute.ownKey);
        final answer = Completer<http.Response>();
        internet.instead = (_) => answer.future;
        final waiting = ask();
        await Future<void>.delayed(Duration.zero);
        await change();
        answer.complete(FakeInternet.completion(planJson));
        expect(await waiting, isA<StrategyStale>());
      }
    });

    test('while offline neither route sends, even with both set up', () async {
      await controller.startTrial();
      await controller.saveOwnKey(fakeKey);
      final held = controller.previewStrategy(question)!;
      await controller.setAiEnabled(false);
      internet.sent.clear();
      expect(controller.previewStrategy(question), isNull);
      await expectLater(controller.sendStrategy(held), throwsStateError);
      expect(internet.sent, isEmpty);
    });
  });

  test('cancelled write finishes cleanup before the replacement key is stored', () async {
    final slot = SlowCodeStore();
    final connection = internet.ownKey(slot);
    final first = connection.save(fakeKey);
    await slot.writing;
    connection.release();
    const replacement = '${fakeKey}B';
    final second = connection.save(replacement);
    await Future<void>.delayed(Duration.zero);
    expect(slot.code, isNull);
    slot.finish();
    expect(await first, AiProblem.notConnected);
    expect(await second, isNull);
    final restarted = internet.ownKey(slot);
    await restarted.load();
    expect(restarted.hasKey, isTrue);
    expect(slot.code == replacement, isTrue);
    expect(internet.sent, isEmpty);
  });

  group('erasing', () {
    setUp(() async {
      await controller.startTrial();
      await controller.saveOwnKey(fakeKey);
    });

    test('the key goes offline and keeps the trial', () async {
      await controller.eraseOwnKey();
      expect((key.code, pass.code, controller.activeRoute), (null, trialToken, null));
      await open();
      expect((ownKey.hasKey, controller.activeRoute), (false, null));
    });

    test('a key that isn’t in use leaves the trial on', () async {
      await controller.useRoute(AiRoute.gateway);
      await controller.eraseOwnKey();
      expect((key.code, controller.activeRoute), (null, AiRoute.gateway));
    });

    test('everything deletes both secrets', () async {
      await controller.eraseAll();
      expect((key.code, pass.code, controller.activeRoute), (null, null, null));
    });

    test('everything still deletes the key if the pass is stuck', () async {
      pass.failDelete = true;
      await expectLater(controller.eraseAll(), throwsA(anything));
      expect(key.code, isNull);
    });
  });

  test('a stored route this version doesn’t know means offline', () {
    final json = const LedgerData(aiEnabled: true).toJson();
    expect(LedgerData.fromJson(json).aiEnabled, isTrue);
    expect(LedgerData.fromJson({...json}..remove('ai_route')).aiEnabled, isTrue);
    expect(LedgerData.fromJson({...json, 'ai_route': 'cloud'}).aiEnabled, isFalse);
  });
}

class _Always extends http.BaseClient {
  _Always(this._body);
  final String _body;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async =>
      http.StreamedResponse(Stream.value(utf8.encode(_body)), 200);
}
