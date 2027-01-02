import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:unisync/account.dart';
import 'package:unisync/api.dart';
import 'package:unisync/main.dart';
import 'package:unisync/phone_login.dart';
import 'package:unisync/planner.dart';
import 'package:unisync/widgets.dart';

http.Response reply(Object data, [int status = 200]) =>
    http.Response(jsonEncode(data), status);

const session = {
  'token': 'session-a',
  'handle': 'Mina_23',
  'expires_in': 43200,
};

void main() {
  test(
    'a server without SMS never receives a phone number from the app',
    () async {
      final requests = <http.Request>[];
      final api = CampusApi(
        client: MockClient((r) async {
          requests.add(r);
          return reply({'configured': false});
        }),
      );
      addTearDown(api.close);
      await expectLater(
        api.requestCode('+12025550101'),
        throwsA(isA<ApiError>()),
      );
      final probe = requests.single;
      expect(probe.method, 'GET');
      expect(probe.url.path, endsWith('/api/auth/status'));
      expect(probe.url.query, isEmpty);
      expect(probe.body, isEmpty);
      if (!const bool.hasEnvironment('UNISYNC_API')) {
        expect(probe.url.origin, CampusApi.pilotOrigin);
        expect(probe.url.scheme, 'https');
      }
    },
    skip: !CampusApi.enabled,
  );

  test('Pakistani and international numbers use one canonical form', () {
    expect(normalizePhone('0300 123 4567'), '+923001234567');
    expect(normalizePhone('92-300-1234567'), '+923001234567');
    expect(normalizePhone('+92 (300) 1234567'), '+923001234567');
    expect(normalizePhone('+1 202 555 0104'), '+12025550104');
    for (final raw in ['03000', '+923123', '123456789', '+00', '+hello']) {
      expect(normalizePhone(raw), isNull);
    }
  });

  testWidgets('a cold start only offers phone authentication', (t) async {
    t.view.physicalSize = const Size(320, 580);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const OnlineApp());
    await t.pumpAndSettle();
    expect(find.text('Sign in by phone'), findsOneWidget);
    expect(find.text('Find time'), findsNothing);
    expect(find.text('Load sample week'), findsNothing);
    expect(find.text('Chats'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('a new phone must verify its code and claim a nickname', (
    t,
  ) async {
    var opened = false;
    final api = CampusApi(
      client: MockClient((r) async {
        if (r.url.path.endsWith('/auth/status')) {
          return reply({'configured': true});
        }
        final data = jsonDecode(r.body);
        switch (r.url.pathSegments.last) {
          case 'send':
            expect(data['phone'], '+923001234567');
            return reply({'challenge': 'unique-request', 'retry_after': 45});
          case 'verify':
            expect(data['challenge'], 'unique-request');
            if (data['code'] != '123456') {
              return reply({'detail': 'Try again'}, 400);
            }
            return reply({'ticket': 'one-use-ticket'});
          case 'profile':
            expect(data, {'ticket': 'one-use-ticket', 'nickname': 'Mina_23'});
            return reply(session);
          default:
            fail('Unexpected request');
        }
      }),
    );
    addTearDown(api.close);
    await t.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        home: PhoneLogin(api, () async {
          opened = true;
        }),
      ),
    );
    Future<void> step(String value, String button) async {
      await t.enterText(find.byType(TextField), value);
      await t.ensureVisible(find.text(button));
      await t.tap(find.text(button));
      await t.pumpAndSettle();
    }

    await step('03001234567', 'Send code');
    await step('111111', 'Verify code');
    expect(find.text('Try again'), findsOneWidget);
    expect(api.signedIn, isFalse);
    await step('123456', 'Verify code');
    expect(find.text('Choose your nickname'), findsOneWidget);
    expect(opened, isFalse);
    await step('Mina_23', 'Save nickname');
    expect(opened, isTrue);
    expect(api.handle, 'Mina_23');
    api.close();
    await t.pumpWidget(const SizedBox());
  }, skip: !CampusApi.enabled);

  test(
    'a mismatched planner and an expired session cannot be reused',
    () async {
      var expired = 0;
      final api = CampusApi(
        onExpired: () => expired++,
        client: MockClient((r) async {
          if (r.url.path.endsWith('/verify')) return reply(session);
          expect(r.headers['Authorization'], 'Bearer session-a');
          if (r.url.path.endsWith('/planner')) {
            return reply({'handle': 'Ali', 'revision': 0, 'snapshot': null});
          }
          return reply({'detail': 'Sign in again'}, 401);
        }),
      );
      addTearDown(api.close);
      await api.verifyCode('challenge', '123456');
      await expectLater(AccountPlanner.load(api), throwsA(isA<ApiError>()));
      await expectLater(api.send('chats'), throwsA(isA<ApiError>()));
      expect(api.handle, isNull);
      expect(api.signedIn, isFalse);
      expect(expired, 1);
    },
    skip: !CampusApi.enabled,
  );

  test('save edits in order and stop on an edit from another device', () async {
    final gate = Completer<void>();
    final first = Completer<void>();
    final revisions = <int>[];
    final api = CampusApi(
      client: MockClient((r) async {
        if (r.url.path.endsWith('/verify')) return reply(session);
        if (r.method == 'GET') {
          return reply({'handle': 'Mina_23', 'revision': 0, 'snapshot': null});
        }
        final data = jsonDecode(r.body);
        revisions.add(data['revision']);
        if (revisions.length == 1) {
          first.complete();
          await gate.future;
        }
        if (revisions.length == 3) return reply({'detail': 'Stale'}, 409);
        return reply({'revision': revisions.length});
      }),
    );
    addTearDown(api.close);
    await api.verifyCode('challenge', '123456');
    final account = await AccountPlanner.load(api);
    addTearDown(account.dispose);
    final plan = Planner.empty('Mina_23')..addPerson('A');
    account.save(plan.encode());
    await first.future;
    plan.addPerson('B');
    account.save(plan.encode());
    gate.complete();
    await account.flush();
    expect(revisions, [0, 1]);
    expect(account.unsaved, isFalse);
    plan.addPerson('C');
    account.save(plan.encode());
    await account.flush();
    expect(account.conflict, isTrue);
    expect(account.unsaved, isTrue);
    await account.check();
    expect(revisions, [0, 1, 2]);
  }, skip: !CampusApi.enabled);
}
