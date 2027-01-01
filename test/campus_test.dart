import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:unisync/api.dart';
import 'package:unisync/campus_page.dart';
import 'package:unisync/planner.dart';
import 'package:unisync/widgets.dart';

void main() {
  test('only your busy times are shared with friends', () {
    final p = Planner.empty('Zaid');
    p.addPerson('Ali');
    p.entries.addAll([
      const Booking('Private class', 'Room 22', 1, 480, 540, [1]),
      const Booking('Tutorial', 'A1', 0, 540, 600, [0]),
      const Booking('Meeting', 'Lab', 2, 690, 750, [0, 1], session: true),
    ]);
    expect(busyTimes(p), [
      {'day': 0, 'start': 540, 'end': 600},
      {'day': 2, 'start': 690, 'end': 750},
    ]);
  });

  testWidgets('sign in, compare, share, browse the board and sign out', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 870);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    int? shared;
    final api = CampusApi(
      client: MockClient((r) async {
        http.Response send(Object json) => http.Response(jsonEncode(json), 200);
        if (r.url.path.endsWith('/auth/verify')) {
          return send({
            'token': 'demo-token',
            'handle': 'alice',
            'expires_in': 43200,
          });
        }
        expect(r.headers['Authorization'], 'Bearer demo-token');
        switch (r.url.pathSegments.last) {
          case 'friends':
            return send({
              'handle': 'alice',
              'friends': [
                {
                  'handle': 'sana',
                  'shared_at': 1700000000,
                  'intervals': [
                    {'day': 0, 'start': 480, 'end': 600},
                  ],
                },
              ],
              'shared_at': shared,
              'tutor': false,
            });
          case 'posts':
            return send({
              'posts': [
                {
                  'id': 1,
                  'category': 'Market',
                  'title': 'Book',
                  'body': 'Algorithms textbook',
                  'author': 'sana',
                  'created': 1700000000,
                  'replies': [],
                },
              ],
            });
          case 'availability':
            expect(jsonDecode(r.body), {'intervals': []});
            shared = 1700000000;
        }
        return send({});
      }),
    );
    addTearDown(api.close);
    await api.verifyCode('challenge', '123456');
    await t.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: CampusPage(api, Planner.empty('Alice')),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    Future<void> tap(String label) async {
      final f = find.text(label).first;
      await t.ensureVisible(f);
      await t.tap(f);
      await t.pumpAndSettle();
    }

    expect(find.text('@sana'), findsOneWidget);
    await t.tap(find.byType(Checkbox));
    await t.pumpAndSettle();
    expect(find.text('10:00 AM – 6:00 PM'), findsOneWidget);
    await tap('Share busy hours');
    await tap('Share hours');
    expect(find.text('Stop sharing'), findsOneWidget);
    await tap('Board');
    expect(find.text('Book'), findsOneWidget);
    await t.tap(find.byTooltip('Sign out'));
    await t.pumpAndSettle();
    expect(find.text('Sign in by phone to continue.'), findsOneWidget);
    expect(api.signedIn, isFalse);
    expect(t.takeException(), isNull);
  }, skip: !CampusApi.enabled);
}
