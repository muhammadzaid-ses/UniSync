import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:unisync/api.dart';
import 'package:unisync/chats.dart';
import 'package:unisync/widgets.dart';

void main() {
  testWidgets(
    'use exact friend nicknames and let the server identify the sender',
    (t) async {
      t.view.physicalSize = const Size(320, 700);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      const room = {
        'id': 1,
        'direct': false,
        'name': 'Study group',
        'members': ['Hira_SE', 'Mina_23'],
        'pending': false,
      };
      var created = false;
      final messages = <Map<String, dynamic>>[];
      final api = CampusApi(
        client: MockClient((r) async {
          http.Response reply(Object data) =>
              http.Response(jsonEncode(data), 200);
          if (r.url.path.endsWith('/verify')) {
            return reply({
              'handle': 'Mina_23',
              'token': 'fixture',
              'expires_in': 43200,
            });
          }
          expect(r.headers['Authorization'], 'Bearer fixture');
          switch (r.url.pathSegments.last) {
            case 'friends':
              return reply({
                'friends': [
                  {'handle': 'Hira_SE'},
                ],
              });
            case 'chats':
              if (r.method == 'GET') {
                return reply({
                  'chats': [if (created) room],
                });
              }
              expect(jsonDecode(r.body), {
                'members': ['Hira_SE'],
                'direct': false,
                'name': 'Study group',
              });
              created = true;
              return reply({'id': 1});
            case 'messages':
              if (r.method == 'GET') {
                return reply({
                  'chat': room,
                  'more': false,
                  'messages': messages,
                });
              }
              final data = jsonDecode(r.body) as Map;
              expect(data.keys, unorderedEquals(['body', 'nonce']));
              expect(data['body'], 'Free at noon?');
              messages.add({
                'id': 1,
                'body': data['body'],
                'sender': 'Mina_23',
                'sent': 1700000000,
              });
              return reply({'id': 1});
            default:
              fail('Unexpected chat request');
          }
        }),
      );
      addTearDown(api.close);
      await api.verifyCode('challenge', '123456');
      await t.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: Scaffold(
            body: SingleChildScrollView(child: ChatsPage(api, () {})),
          ),
        ),
      );
      await t.pumpAndSettle();
      Future<void> tap(String label) async {
        final item = find.text(label).last;
        await t.ensureVisible(item);
        await t.tap(item);
        await t.pumpAndSettle();
      }

      await tap('New group');
      await t.enterText(find.byType(TextField), 'Study group');
      await tap('@Hira_SE');
      await tap('Create group');
      expect(created, isTrue);
      expect(find.text('@Hira_SE · @Mina_23'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'Free at noon?');
      await t.tap(find.byTooltip('Send message'));
      await t.pumpAndSettle();
      expect(find.text('@Mina_23'), findsOneWidget);
      expect(find.text('Free at noon?'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      api.close();
    },
    skip: !CampusApi.enabled,
  );
}
