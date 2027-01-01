import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'campus_page.dart' show sharedAt;
import 'editors.dart';
import 'widgets.dart';

typedef _Json = Map<String, dynamic>;

class ChatsPage extends StatefulWidget {
  const ChatsPage(this.api, this.openFriends, {super.key});
  final CampusApi api;
  final VoidCallback openFriends;
  @override
  State<ChatsPage> createState() => _ChatsState();
}

class _ChatsState extends State<ChatsPage> {
  List<_Json>? items;
  List<String> friends = [];
  String? error;
  Timer? poll;
  bool busy = false, fetching = false;

  @override
  void initState() {
    super.initState();
    refresh();
    poll = Timer.periodic(const Duration(seconds: 6), (_) {
      if (!busy && ModalRoute.of(context)?.isCurrent == true) refresh();
    });
  }

  @override
  void dispose() {
    poll?.cancel();
    super.dispose();
  }

  Future<void> refresh() async {
    if (fetching || !mounted) return;
    fetching = true;
    try {
      final data = await widget.api.send('chats');
      if (mounted) {
        setState(() {
          items = List<_Json>.from(data['chats']);
          error = null;
        });
      }
    } on ApiError catch (e) {
      if (mounted) setState(() => error = e.message);
    } finally {
      fetching = false;
    }
  }

  Future<void> open(int id) async {
    if (!mounted) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => ChatRoom(widget.api, id)),
    );
    await refresh();
  }

  Future<void> action(Future<void> Function() work) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await work();
    } on ApiError catch (e) {
      if (mounted) setState(() => error = e.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> create(bool direct) => action(() async {
    final data = await widget.api.send('friends');
    if (!mounted) return;
    friends = [for (final peer in data['friends']) peer['handle'] as String];
    final choice = await showDialog<_Json>(
      context: context,
      builder: (_) => _ChooseFriends(friends, direct),
    );
    if (choice == null || !mounted) return;
    if (choice['connect'] == true) {
      widget.openFriends();
      return;
    }
    final chat = await widget.api.send('chats', data: choice);
    await open(chat['id']);
  });

  Future<void> respond(int id, String decision) => action(() async {
    await widget.api.send('chats/$id/membership', data: {'action': decision});
    await refresh();
    if (decision == 'accept') await open(id);
  });

  Widget item(_Json chat) {
    final pending = chat['pending'] == true;
    final direct = chat['direct'] == true;
    final last = chat['last'];
    final label = direct ? '@${chat["name"]}' : chat['name'] as String;
    final participants = (chat['members'] as List)
        .map((s) => '@$s')
        .join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Panel(
        pad: 0,
        child: Column(
          children: [
            ListTile(
              contentPadding: const EdgeInsets.symmetric(
                vertical: 9,
                horizontal: 16,
              ),
              onTap: pending ? null : () => open(chat['id']),
              leading: direct
                  ? Face(chat['id'], chat['name'], size: 42)
                  : const CircleAvatar(
                      backgroundColor: latte,
                      child: Icon(Icons.groups_outlined, color: brown),
                    ),
              title: Text(
                label,
                style: type(16, weight: 800),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                pending
                    ? 'Invited by @${chat["creator"]} · $participants'
                    : last != null
                    ? '@${last["sender"]}  ·  ${last["body"]}'
                    : direct
                    ? 'Start a conversation'
                    : participants,
                style: type(13, color: secondary, weight: 500),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: pending
                  ? null
                  : const Icon(Icons.chevron_right_rounded),
            ),
            if (pending) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'Members can see your nickname and the full group history.',
                  style: type(12, color: secondary),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(10),
                child: Wrap(
                  spacing: 10,
                  children: [
                    TextButton(
                      onPressed: busy
                          ? null
                          : () => respond(chat['id'], 'decline'),
                      child: const Text('Decline'),
                    ),
                    FilledButton(
                      onPressed: busy
                          ? null
                          : () => respond(chat['id'], 'accept'),
                      child: const Text('Join group'),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(child: Text('Chats', style: heading(36))),
          IconButton(
            onPressed: refresh,
            tooltip: 'Refresh chats',
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      gap(12),
      Wrap(
        spacing: 10,
        runSpacing: 8,
        children: [
          FilledButton.icon(
            onPressed: busy ? null : () => create(true),
            icon: const Icon(Icons.edit_square, size: 18),
            label: const Text('New chat'),
          ),
          OutlinedButton.icon(
            onPressed: busy ? null : () => create(false),
            icon: const Icon(Icons.group_add_outlined, size: 19),
            label: const Text('New group'),
          ),
        ],
      ),
      gap(18),
      if (error != null) Text(error!, style: type(14, color: warning)),
      if (items == null && error == null) const LinearProgressIndicator(),
      if (items?.isEmpty == true) ...[
        Cover(
          desk: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Kicker('STUDY TOGETHER', Icons.forum_outlined),
              gap(12),
              Text('Start with a friend', style: heading(28, color: paper)),
              gap(9),
              Text(
                'Exchange a friend code in Campus, then start a chat or invite your study group.',
                style: type(13, color: paper, weight: 500),
              ),
              gap(18),
              CoverButton('Find friends', widget.openFriends),
            ],
          ),
        ),
      ],
      if (items != null)
        for (final chat in items!) item(chat),
      gap(12),
      Text(
        'Only profile nicknames appear in chats. Phone numbers and personal timetables stay private.',
        style: type(13, color: secondary, weight: 500),
        textAlign: TextAlign.center,
      ),
    ],
  );
}

class _ChooseFriends extends StatefulWidget {
  const _ChooseFriends(this.friends, this.direct);
  final List<String> friends;
  final bool direct;
  @override
  State<_ChooseFriends> createState() => _ChooseFriendsState();
}

class _ChooseFriendsState extends State<_ChooseFriends> {
  String title = '';
  final chosen = <String>{};
  @override
  Widget build(BuildContext context) =>
      FormBox(widget.direct ? 'New chat' : 'New group', [
        if (widget.friends.isEmpty) ...[
          Text(
            'Connect with a friend using an invite code first.',
            style: type(14),
          ),
          gap(14),
          FilledButton(
            onPressed: () => Navigator.pop(context, {'connect': true}),
            child: const Text('Find friends'),
          ),
        ] else ...[
          if (!widget.direct) ...[
            TextField(
              maxLength: 55,
              decoration: const InputDecoration(labelText: 'Group name'),
              onChanged: (s) => setState(() => title = s.trim()),
            ),
            gap(8),
            Text(
              'Invite up to 24 friends by their own nicknames. Each person decides whether to join.',
              style: type(13, color: secondary),
            ),
          ],
          gap(8),
          for (final friend in widget.friends)
            if (widget.direct)
              ListTile(
                leading: Face(1, friend),
                title: Text('@$friend', style: type(15)),
                onTap: () => Navigator.pop(context, {
                  'direct': true,
                  'members': [friend],
                }),
              )
            else
              CheckboxListTile(
                value: chosen.contains(friend),
                title: Text('@$friend', style: type(15)),
                onChanged: (v) => setState(() {
                  if (v!) {
                    chosen.add(friend);
                  } else {
                    chosen.remove(friend);
                  }
                }),
              ),
          if (!widget.direct)
            FilledButton(
              onPressed: title.isEmpty || chosen.isEmpty || chosen.length > 24
                  ? null
                  : () => Navigator.pop(context, {
                      'direct': false,
                      'name': title,
                      'members': chosen.toList(),
                    }),
              child: const Text('Create group'),
            ),
        ],
      ]);
}

class ChatRoom extends StatefulWidget {
  const ChatRoom(this.api, this.id, {super.key});
  final CampusApi api;
  final int id;
  @override
  State<ChatRoom> createState() => _RoomState();
}

class _RoomState extends State<ChatRoom> {
  final input = TextEditingController();
  final scroll = ScrollController();
  final messages = <_Json>[];
  Timer? poll;
  _Json? chat;
  bool more = false,
      sending = false,
      fetching = false,
      refreshAgain = false,
      revoked = false;
  String? error, retryBody, retryNonce;
  String get path => 'chats/${widget.id}';

  @override
  void initState() {
    super.initState();
    load();
    poll = Timer.periodic(const Duration(seconds: 3), (_) {
      if (ModalRoute.of(context)?.isCurrent == true) load();
    });
  }

  @override
  void dispose() {
    poll?.cancel();
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  Future<void> load({bool older = false}) async {
    if (!mounted || revoked) return;
    if (fetching) {
      refreshAgain = true;
      return;
    }
    fetching = true;
    final initial = chat == null;
    final edge = messages.isEmpty
        ? ''
        : older
        ? '?before=${messages.first["id"]}'
        : '?after=${messages.last["id"]}';
    try {
      final data = await widget.api.send('$path/messages$edge');
      if (!mounted) return;
      final received = List<_Json>.from(data['messages']);
      setState(() {
        error = null;
        chat = data['chat'];
        if (initial || older) more = data['more'];
        if (older) {
          messages.insertAll(0, received);
        } else {
          messages.addAll(received);
        }
      });
      if (!older && data['more'] == true) refreshAgain = true;
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        error = e.message;
        if (e.status == 404) {
          revoked = true;
          poll?.cancel();
          chat = null;
          messages.clear();
        }
      });
    } finally {
      fetching = false;
      if (refreshAgain && mounted) {
        refreshAgain = false;
        unawaited(load());
      }
    }
  }

  Future<void> send() async {
    final body = input.text.trim();
    if (sending || body.isEmpty || revoked) return;
    if (body.length > 2000) {
      setState(() => error = 'Keep each message under 2,000 characters.');
      return;
    }
    if (retryBody != body) {
      final rng = Random.secure();
      retryBody = body;
      retryNonce = base64Url.encode(List.generate(18, (_) => rng.nextInt(256)));
    }
    setState(() => sending = true);
    try {
      await widget.api.send(
        '$path/messages',
        data: {'body': body, 'nonce': retryNonce},
      );
      if (!mounted) return;
      if (input.text.trim() == body) input.clear();
      retryBody = null;
      await load();
      if (mounted && scroll.hasClients) scroll.jumpTo(0);
    } on ApiError catch (e) {
      if (mounted) setState(() => error = e.message);
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<void> leave() async {
    final yes = await confirm(
      context,
      'Leave this group?',
      'You’ll lose access to this chat. Your earlier messages remain visible to the other members.',
      'Leave group',
    );
    if (!mounted || !yes) return;
    try {
      await widget.api.send('$path/membership', data: {'action': 'leave'});
      if (mounted) Navigator.pop(context);
    } on ApiError catch (e) {
      if (mounted) setState(() => error = e.message);
    }
  }

  Widget bubble(_Json row) {
    final mine = row['sender'] == widget.api.handle;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: min(500, MediaQuery.sizeOf(context).width * .78),
        ),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
        decoration: BoxDecoration(
          color: mine ? brown : paper,
          borderRadius: curve(18),
          boxShadow: lift,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '@${row["sender"]}',
              style: type(12, color: mine ? latte : accent, weight: 800),
            ),
            gap(5),
            SelectableText(
              row['body'],
              style: type(15, color: mine ? paper : ink, weight: 500),
            ),
            gap(6),
            Text(
              sharedAt(row['sent']),
              style: type(11, color: mine ? latte : secondary, weight: 500),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final direct = chat?['direct'] == true;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              children: [
                Row(
                  children: [
                    const BackButton(),
                    Expanded(
                      child: Text(
                        chat == null
                            ? 'Chat'
                            : '${direct ? "@" : ""}${chat!["name"]}',
                        style: heading(24),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Refresh',
                      onPressed: load,
                      icon: const Icon(Icons.refresh_rounded),
                    ),
                    if (chat != null && !direct)
                      IconButton(
                        tooltip: 'Leave group',
                        onPressed: leave,
                        icon: const Icon(Icons.logout_outlined),
                      ),
                  ],
                ),
                if (chat != null && !direct)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Text(
                        (chat!['members'] as List)
                            .map((m) => '@$m')
                            .join(' · '),
                        style: type(13, color: secondary),
                      ),
                    ),
                  ),
                const Divider(height: 1),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: Text(error!, style: type(13, color: warning)),
                  ),
                Expanded(
                  child: messages.isEmpty
                      ? Center(
                          child: Text(
                            chat == null
                                ? (revoked
                                      ? 'Chat unavailable'
                                      : 'Opening chat…')
                                : 'No messages yet',
                            style: type(14, color: secondary),
                          ),
                        )
                      : ListView.builder(
                          reverse: true,
                          controller: scroll,
                          padding: const EdgeInsets.all(16),
                          itemCount: messages.length + (more ? 1 : 0),
                          itemBuilder: (_, i) => i == messages.length
                              ? TextButton(
                                  onPressed: () => load(older: true),
                                  child: const Text('Earlier messages'),
                                )
                              : bubble(messages[messages.length - i - 1]),
                        ),
                ),
                if (chat != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 14),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: input,
                            maxLines: 4,
                            minLines: 1,
                            decoration: const InputDecoration(
                              hintText: 'Write a message',
                              filled: true,
                              fillColor: paper,
                            ),
                          ),
                        ),
                        space(9),
                        IconButton.filled(
                          onPressed: sending ? null : send,
                          tooltip: 'Send message',
                          icon: const Icon(Icons.send_rounded),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
