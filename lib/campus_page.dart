import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'academics.dart';
import 'api.dart';
import 'campus.dart';
import 'editors.dart';
import 'planner.dart';
import 'widgets.dart';

typedef RecordData = Map<String, dynamic>;
const categories = ['Market', 'Lost & found', 'Events', 'Communities'];

/// The request format is intentionally separate from the local backup format.
List<Map<String, int>> busyTimes(Planner p) => [
  for (final b in p.entries)
    if (b.members.contains(0)) {'day': b.day, 'start': b.start, 'end': b.end},
];

String sharedAt(int stamp) {
  final date = DateTime.fromMillisecondsSinceEpoch(
    stamp * 1000,
    isUtc: true,
  ).add(const Duration(hours: 5));
  return '${dateLabel(date)} · ${clock(minuteOfDay(date))} PKT';
}

class CampusPage extends StatefulWidget {
  const CampusPage(this.api, this.plan, {super.key});
  final CampusApi api;
  final Planner plan;
  @override
  State<CampusPage> createState() => _CampusPageState();
}

class _CampusPageState extends State<CampusPage> {
  CampusApi get api => widget.api;
  RecordData? profile;
  List<RecordData> posts = [];
  final selected = <String>{};
  final handle = TextEditingController();
  final password = TextEditingController();
  final question = TextEditingController();
  bool registering = false, busy = false;
  int section = 0;
  String category = categories.first;
  String? issue, answer;

  @override
  void initState() {
    super.initState();
    if (api.signedIn) run(refresh);
  }

  @override
  void dispose() {
    handle.dispose();
    password.dispose();
    question.dispose();
    super.dispose();
  }

  Future<void> run(Future<void> Function() work) async {
    if (busy || !mounted) return;
    setState(() {
      busy = true;
      issue = null;
    });
    try {
      await work();
    } on ApiError catch (e) {
      issue = e.message;
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
          if (!api.signedIn) {
            profile = null;
            posts = [];
            selected.clear();
            section = 0;
            answer = null;
            question.clear();
          }
        });
      }
    }
  }

  Future<void> refresh() async {
    profile = await api.send('friends');
    final friends = List<RecordData>.from(profile!['friends']);
    selected.retainAll(
      friends.where((f) => f['intervals'] != null).map((f) => f['handle']),
    );
    if (profile!['tutor'] != true && section == 2) section = 0;
    if (section == 1) await fetchBoard();
  }

  Future<void> fetchBoard() async {
    posts = List<RecordData>.from((await api.send('posts'))['posts']);
  }

  Future<void> change(String path, [RecordData data = const {}]) =>
      run(() async {
        await api.send(path, data: data);
        await refresh();
      });

  Widget account() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ClipRRect(
        borderRadius: curve(22),
        child: Stack(
          children: [
            const Positioned.fill(child: Campus()),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 34, 16, 34),
              child: FractionallySizedBox(
                widthFactor: .58,
                child: Text(
                  'Meet your\ncampus',
                  style: type(26, color: white, weight: 800, spacing: -.8),
                ),
              ),
            ),
          ],
        ),
      ),
      gap(15),
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              registering ? 'Create an account' : 'Campus sign in',
              style: type(20, weight: 800),
            ),
            gap(8),
            Text(
              'Connect with friends or post on the board. Your local planner stays on this device, even when you sign out.',
              style: type(13, weight: 500, color: secondary),
            ),
            gap(18),
            TextField(
              controller: handle,
              maxLength: 24,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'Username',
                helperText: '3–24 letters, digits or underscores',
                counterText: '',
              ),
            ),
            gap(14),
            TextField(
              controller: password,
              maxLength: 128,
              obscureText: true,
              enableSuggestions: false,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'Password',
                helperText: 'At least 12 characters',
                counterText: '',
              ),
            ),
            gap(16),
            FilledButton(
              onPressed: () => run(() async {
                final name = handle.text.trim().toLowerCase();
                if (!RegExp(r'^[a-z0-9_]{3,24}$').hasMatch(name) ||
                    password.text.length < 12) {
                  throw const ApiError(
                    'Check your username and password length.',
                  );
                }
                await api.signIn(name, password.text, registering);
                if (!mounted) return;
                password.clear();
                await refresh();
              }),
              child: Text(registering ? 'Create account' : 'Sign in'),
            ),
            TextButton(
              onPressed: () => setState(() {
                registering = !registering;
                issue = null;
              }),
              child: Text(
                registering
                    ? 'Already registered? Sign in'
                    : 'Create a campus account',
              ),
            ),
          ],
        ),
      ),
    ],
  );

  Future<void> invite() => run(() async {
    final code = (await api.send('invite', data: {}))['code'] as String;
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => FormBox('Friend invite', [
        Text(
          'Give this one-use code to one friend. It expires in 15 minutes. Creating another code cancels this one.',
          style: type(14, weight: 500),
        ),
        gap(12),
        SelectableText(code, style: type(16, color: pine)),
        gap(12),
        FilledButton(
          onPressed: () async {
            try {
              await Clipboard.setData(ClipboardData(text: code));
              if (ctx.mounted) Navigator.pop(ctx);
            } catch (_) {
              if (ctx.mounted) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(
                    content: Text('Select the code to copy it manually.'),
                  ),
                );
              }
            }
          },
          child: const Text('Copy code'),
        ),
      ]),
    );
  });

  Future<void> accept() async {
    var code = '';
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => FormBox('Use invite', [
        TextFormField(
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Friend code'),
          onChanged: (v) => code = v,
        ),
        gap(14),
        Text(
          'New friends can see your shared hours while sharing is on.',
          style: type(13, weight: 500),
        ),
        gap(14),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, code.trim()),
          child: const Text('Connect'),
        ),
      ]),
    );
    if (value != null && mounted) await change('accept', {'code': value});
  }

  Future<void> publish() async {
    final hours = busyTimes(widget.plan);
    final yes = await confirm(
      context,
      'Share your busy hours?',
      'Send ${hours.length} weekly time ranges to all current and future friends. Names, subjects and locations stay here. Update after changes or stop sharing at any time.',
      'Share hours',
    );
    if (mounted && yes) await change('availability', {'intervals': hours});
  }

  Widget compare(List<RecordData> friends) {
    final p = widget.plan;
    final peers = friends.where((f) => selected.contains(f['handle'])).toList();
    final slots = <Widget>[];
    for (var day = 0; day < 7; day++) {
      final busy = <Span>[
        ...p.forMember(0, day),
        for (final peer in peers)
          for (final interval in peer['intervals'])
            if (interval['day'] == day)
              Span(interval['start'], interval['end']),
      ];
      final breaks = openings(busy, p.minimum);
      if (breaks.isEmpty) continue;
      final best = breaks.reduce((a, b) => a.minutes >= b.minutes ? a : b);
      slots.add(
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Wrap(
            spacing: 14,
            children: [
              SizedBox(width: 90, child: Text(weekdays[day], style: type(14))),
              Text(best.label, style: type(14, color: accent)),
            ],
          ),
        ),
      );
    }
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Shared breaks', style: type(18, weight: 800)),
          gap(6),
          Text(
            'Your week and ${peers.length} selected · at least ${p.minimum} min. Refresh to check for updates.',
            style: type(13, color: secondary, weight: 500),
          ),
          if (slots.isEmpty) ...[
            gap(12),
            const Text('No common breaks this week.'),
          ] else
            ...slots,
        ],
      ),
    );
  }

  Widget friendsPanel(RecordData user) {
    final list = List<RecordData>.from(user['friends']);
    final shared = user['shared_at'] as int?;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                shared == null
                    ? 'Your hours are private'
                    : 'Sharing busy hours',
                style: type(17, weight: 800),
              ),
              gap(6),
              Text(
                shared == null
                    ? 'Share a snapshot to help friends find a break. Only the hours marked for you are included.'
                    : 'Last updated ${sharedAt(shared)}. Refresh your shared hours after timetable changes.',
                style: type(13, color: secondary, weight: 500),
              ),
              gap(12),
              Wrap(
                spacing: 8,
                children: [
                  FilledButton(
                    onPressed: publish,
                    child: Text(
                      shared == null ? 'Share busy hours' : 'Update hours',
                    ),
                  ),
                  if (shared != null)
                    TextButton(
                      onPressed: () =>
                          change('availability', {'intervals': null}),
                      child: const Text('Stop sharing'),
                    ),
                ],
              ),
            ],
          ),
        ),
        gap(16),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Friends', style: type(18, weight: 800)),
              Wrap(
                spacing: 10,
                children: [
                  TextButton.icon(
                    onPressed: invite,
                    icon: const Icon(Icons.person_add_alt_outlined, size: 18),
                    label: const Text('Invite'),
                  ),
                  TextButton(onPressed: accept, child: const Text('Use code')),
                ],
              ),
              Text(
                list.isEmpty
                    ? 'Swap a code to connect with a classmate.'
                    : 'Select friends to compare availability.',
                style: type(13, color: secondary, weight: 500),
              ),
              for (final f in list)
                Row(
                  children: [
                    Checkbox(
                      value: selected.contains(f['handle']),
                      onChanged: f['intervals'] == null
                          ? null
                          : (v) => setState(() {
                              if (v!) {
                                selected.add(f['handle']);
                              } else {
                                selected.remove(f['handle']);
                              }
                            }),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('@${f['handle']}', style: type(14)),
                          Text(
                            f['shared_at'] == null
                                ? 'Private'
                                : sharedAt(f['shared_at']),
                            style: type(12, color: secondary),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Remove ${f['handle']}',
                      onPressed: () async {
                        final ok = await confirm(
                          context,
                          'Remove friend?',
                          'Stop access to each other’s shared hours and cancel your pending code.',
                          'Remove',
                        );
                        if (ok && mounted) {
                          await change('remove', {'handle': f['handle']});
                        }
                      },
                      icon: const Icon(Icons.person_remove_outlined, size: 20),
                    ),
                  ],
                ),
            ],
          ),
        ),
        if (selected.isNotEmpty) ...[gap(14), compare(list)],
      ],
    );
  }

  Future<void> compose([int? id]) async {
    String title = '', body = '';
    final data = await showDialog<RecordData>(
      context: context,
      builder: (ctx) => FormBox(id == null ? 'New post' : 'Reply', [
        Text(
          'Visible to everyone signed in to this server. Keep private details out of the discussion.',
          style: type(13, weight: 500),
        ),
        gap(12),
        if (id == null)
          TextFormField(
            maxLength: 80,
            decoration: InputDecoration(labelText: '$category title'),
            onChanged: (v) => title = v,
          ),
        TextFormField(
          minLines: 3,
          maxLines: 6,
          maxLength: 600,
          decoration: const InputDecoration(labelText: 'Message'),
          onChanged: (v) => body = v,
        ),
        gap(12),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, <String, dynamic>{
            if (id == null) ...{'title': title.trim(), 'category': category},
            'body': body.trim(),
          }),
          child: const Text('Publish'),
        ),
      ]),
    );
    if (mounted && data != null) {
      await change(id == null ? 'posts' : 'posts/$id/reply', data);
    }
  }

  Widget entry(RecordData item, bool reply, String me) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              '@${item["author"]} · ${sharedAt(item["created"])}',
              style: type(12, color: secondary),
            ),
          ),
          if (item['author'] == me)
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline, size: 19),
              onPressed: () async {
                if (await confirm(
                      context,
                      'Delete this message?',
                      reply
                          ? 'Remove your reply.'
                          : 'This removes the post and all replies.',
                      'Delete',
                    ) &&
                    mounted) {
                  await change(
                    '${reply ? "replies" : "posts"}/${item['id']}/delete',
                  );
                }
              },
            ),
        ],
      ),
      if (!reply) ...[
        gap(6),
        Text(item['title'], style: type(17, weight: 800)),
      ],
      gap(6),
      SelectableText(item['body'], style: type(14, weight: 500)),
    ],
  );

  Widget board(String me) {
    final filtered = posts.where((p) => p['category'] == category);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            for (final v in categories)
              ChoiceChip(
                showCheckmark: false,
                label: Text(v),
                selected: category == v,
                onSelected: (_) => setState(() => category = v),
              ),
          ],
        ),
        gap(12),
        FilledButton.icon(
          onPressed: () => compose(),
          icon: const Icon(Icons.add_rounded),
          label: const Text('New post'),
        ),
        gap(14),
        if (filtered.isEmpty)
          Panel(
            child: Text(
              'No posts here yet.',
              style: type(14, color: secondary),
            ),
          ),
        for (final post in filtered) ...[
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                entry(post, false, me),
                for (final reply in post['replies']) ...[
                  const Divider(height: 24),
                  entry(reply, true, me),
                ],
                TextButton(
                  onPressed: () => compose(post['id']),
                  child: const Text('Reply'),
                ),
              ],
            ),
          ),
          gap(12),
        ],
      ],
    );
  }

  Widget tutor() => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Study tutor', style: type(18, weight: 800)),
        gap(8),
        Text(
          'Only your question goes to the campus model. Check important answers against your notes.',
          style: type(13, color: secondary, weight: 500),
        ),
        gap(12),
        TextField(
          controller: question,
          minLines: 2,
          maxLines: 6,
          maxLength: 600,
          decoration: const InputDecoration(
            hintText: 'Explain an AVL left-right rotation',
          ),
        ),
        gap(10),
        FilledButton(
          onPressed: () => run(() async {
            if (question.text.trim().isEmpty) {
              throw const ApiError('Enter a question.');
            }
            answer = null;
            answer =
                (await api.send(
                      'tutor',
                      data: {'body': question.text.trim()},
                    ))['answer']
                    as String;
          }),
          child: const Text('Ask tutor'),
        ),
        if (answer != null) ...[
          gap(16),
          SelectableText(answer!, style: type(15, weight: 500)),
        ],
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final user = profile;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                user == null ? 'Campus' : '@${user['handle']}',
                style: type(user == null ? 30 : 20, weight: 800),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (api.signedIn) ...[
              IconButton(
                tooltip: 'Refresh',
                onPressed: busy ? null : () => run(refresh),
                icon: const Icon(Icons.refresh_rounded),
              ),
              IconButton(
                tooltip: 'Sign out',
                onPressed: busy ? null : () => run(api.signOut),
                icon: const Icon(Icons.logout_rounded),
              ),
            ],
          ],
        ),
        gap(12),
        if (busy) ...[const LinearProgressIndicator(), gap(12)],
        if (issue != null) ...[
          Text(issue!, style: type(14, color: warning)),
          gap(12),
        ],
        AbsorbPointer(
          absorbing: busy,
          child: user == null
              ? (api.signedIn
                    ? const Text('Refresh to load your account.')
                    : account())
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final (i, label) in [
                          'Friends',
                          'Board',
                          if (user['tutor'] == true) 'Tutor',
                        ].indexed)
                          ChoiceChip(
                            label: Text(label),
                            showCheckmark: false,
                            selected: section == i,
                            onSelected: (_) {
                              setState(() {
                                section = i;
                                issue = null;
                              });
                              if (i == 1) run(fetchBoard);
                            },
                          ),
                      ],
                    ),
                    gap(12),
                    switch (section) {
                      0 => friendsPanel(user),
                      1 => board(user['handle']),
                      _ => tutor(),
                    },
                  ],
                ),
        ),
      ],
    );
  }
}
