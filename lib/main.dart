import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show listEquals;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'account.dart';
import 'phone_login.dart';
import 'chats.dart';

import 'api.dart';
import 'campus_page.dart';
import 'catalog.dart';
import 'section_widgets.dart';
import 'sheet_service.dart';
import 'editors.dart';
import 'import_dialog.dart';
import 'planner.dart';
import 'study.dart';
import 'widgets.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const OnlineApp());
}

/// Replacing the navigator on logout also dismisses every open editor and chat.
class OnlineApp extends StatefulWidget {
  const OnlineApp({super.key});
  @override
  State<OnlineApp> createState() => _OnlineAppState();
}

class _OnlineAppState extends State<OnlineApp> {
  late CampusApi api = CampusApi(onExpired: reset);
  AccountPlanner? account;
  void reset() {
    if (!mounted) return;
    TextInput.finishAutofillContext(shouldSave: false);
    account?.dispose();
    api.close();
    setState(() {
      account = null;
      api = CampusApi(onExpired: reset);
    });
  }

  Future<void> load() async {
    final client = api;
    final next = await AccountPlanner.load(client);
    if (!mounted || api != client) {
      next.dispose();
      return;
    }
    account?.dispose();
    setState(() => account = next);
  }

  @override
  void dispose() {
    account?.dispose();
    api.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final active = account;
    return MaterialApp(
      key: ObjectKey(active ?? api),
      debugShowCheckedModeBanner: false,
      title: 'UniSync',
      theme: appTheme(),
      home: active == null
          ? PhoneLogin(api, load)
          : Workspace(
              active.initial,
              null,
              false,
              SheetService(api),
              account: active,
              reload: load,
            ),
    );
  }
}

class UniSync extends StatelessWidget {
  final Planner plan;
  final Future<void> Function(String data)? save;
  final bool temporary;
  final SheetService? service;
  const UniSync(
    this.plan, {
    super.key,
    this.save,
    this.service,
    this.temporary = false,
  });
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'UniSync',
    theme: appTheme(),
    home: Workspace(plan, save, temporary, service),
  );
}

class Workspace extends StatefulWidget {
  final Planner plan;
  final Future<void> Function(String data)? save;
  final bool temporary;
  final SheetService? service;
  final AccountPlanner? account;
  final Future<void> Function()? reload;
  const Workspace(
    this.plan,
    this.save,
    this.temporary,
    this.service, {
    this.account,
    this.reload,
    super.key,
  });
  @override
  State<Workspace> createState() => _WorkspaceState();
}

class _WorkspaceState extends State<Workspace> with WidgetsBindingObserver {
  Catalog? catalog;
  bool syncing = false;
  String sheetStatus = '';
  Set<int> stale = {};
  Timer? refreshTimer;
  DateTime? lastAttempt;
  SheetService? get service => widget.service;
  bool get online => service?.online ?? false;
  bool get waitingForSheet =>
      service != null && catalog == null && (syncing || sheetStatus.isEmpty);

  @override
  void initState() {
    super.initState();
    if (service != null) {
      WidgetsBinding.instance.addObserver(this);
      unawaited(loadSheet());
      if (online) {
        refreshTimer = Timer.periodic(
          const Duration(minutes: 30),
          (_) => refreshSheet(),
        );
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) widget.account?.check();
    if (state == AppLifecycleState.resumed &&
        online &&
        (lastAttempt == null ||
            DateTime.now().difference(lastAttempt!) >=
                const Duration(minutes: 15))) {
      unawaited(refreshSheet());
    }
  }

  Future<void> loadSheet() async {
    final local = await service!.cached();
    if (!mounted) return;
    if (local != null && catalog == null) install(local);
    if (online) {
      await refreshSheet();
    } else {
      setState(
        () => sheetStatus = local == null
            ? 'Sheet unavailable. Enter classes manually.'
            : 'Offline copy · refresh in the connected app',
      );
    }
  }

  void install(Catalog next) {
    // A new check time or a reordered sheet alone must not create a revision
    // and force another signed-in device to reload its planner.
    List<String> rows() => p.entries.map(jsonEncode).toList()..sort();
    final previous = rows();
    setState(() {
      catalog = next;
      stale = p.syncCatalog(next).toSet();
      sheetStatus = '';
    });
    if (!listEquals(previous, rows())) persist();
  }

  Future<void> refreshSheet() async {
    if (!online || syncing || !mounted) return;
    lastAttempt = DateTime.now();
    setState(() => syncing = true);
    try {
      final next = await service!.fetch();
      if (!mounted) return;
      if (next.sections.isEmpty) throw const FormatException('No sections');
      // A missing daily tab or abrupt layout change must not erase classes.
      final prior = catalog;
      if (prior != null &&
          prior.term == next.term &&
          prior.source == next.source) {
        final incoming = next.rows.map((r) => r.day).toSet();
        if (!incoming.containsAll(prior.rows.map((r) => r.day).toSet())) {
          throw const FormatException('Partial update');
        }
      }
      install(next);
      await service!.store(next);
    } catch (_) {
      if (mounted) {
        setState(
          () => sheetStatus = catalog == null
              ? 'Can’t reach FAST. Retry or enter classes manually.'
              : 'Refresh failed · showing the saved timetable',
        );
      }
    } finally {
      if (mounted) setState(() => syncing = false);
    }
  }

  Future<void> chooseSection(int? id) async {
    if (waitingForSheet) {
      showTab(1);
      tell('Loading the university timetable…');
      return;
    }
    final data = catalog;
    if (data == null) {
      if (id == null) {
        final name = await showDialog<String>(
          context: context,
          builder: (_) => NameEditor(p, null),
        );
        if (!mounted || name == null) return;
        update(() {
          member = p.addPerson(name);
          p.compareWith(member);
        });
        showTab(1);
        tell('Add classes for $name');
      } else {
        if (online) {
          await refreshSheet();
          if (mounted && catalog != null) await chooseSection(id);
        } else {
          tell('No timetable available. Use manual entry or import classes.');
        }
      }
      return;
    }
    final choice = await showDialog<ClassChoice>(
      context: context,
      builder: (_) => PickSection(p, data, id),
    );
    if (!mounted || choice == null) return;
    final section = choice.section;
    final current = catalog!;
    if (section != null &&
        (current.term != data.term || !current.sections.contains(section))) {
      tell('The sheet changed. Choose the section again.');
      return;
    }
    update(() {
      member = id ?? p.addPerson(choice.name);
      if (id == null) p.compareWith(member);
      if (section == null) return;
      final old = p.links[member];
      if (old != null &&
          member != 0 &&
          p.names[member] == old.section &&
          !p.names.containsValue(section)) {
        p.names[member] = section;
      }
      final link =
          old != null &&
              old.section == section &&
              old.source == current.source &&
              old.term == current.term
          ? old.copy()
          : SectionLink(current.source, section, current.term, current.fetched);
      p.applySection(member, link, current);
      stale.remove(member);
      final first = current.rows.where((r) => link.takes(r)).firstOrNull;
      if (first != null) p.day = first.day;
    });
    showTab(1);
    if (section != null) tell('Loaded $section for ${p.names[member]}');
  }

  Future<void> chooseCourses() async {
    final data = catalog!;
    final id = member;
    final picked = await showDialog<SectionLink>(
      context: context,
      builder: (_) => CoursePicker(data, p.links[id]!),
    );
    if (!mounted || picked == null) return;
    if (data != catalog) {
      tell('The sheet changed. Review your courses again.');
      return;
    }
    update(() {
      p.applySection(id, picked, data);
      stale.remove(id);
    });
    tell('Courses updated for ${p.names[id]}');
  }

  late Planner p = widget.plan;
  late bool temporary = widget.temporary;
  int tab = 0, member = 0;
  Future<void> written = Future.value();
  late final api = widget.account?.api ?? CampusApi();
  final scroll = ScrollController();
  static const pages = [
    'Find time',
    'Timetable',
    'Sessions',
    'Study',
    'Chats',
    'Campus',
  ];
  static const icons = [
    Icons.access_time_rounded,
    Icons.calendar_month_outlined,
    Icons.event_available_outlined,
    Icons.school_outlined,
    Icons.forum_outlined,
    Icons.apartment_rounded,
  ];
  @override
  void dispose() {
    refreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    if (widget.account == null) api.close();
    scroll.dispose();
    super.dispose();
  }

  void update(VoidCallback mutate) {
    setState(mutate);
    persist();
  }

  void persist() {
    final snapshot = p.encode();
    widget.account?.save(snapshot);
    if (widget.save == null || temporary) return;
    written = written.then((_) => widget.save!(snapshot)).catchError((
      Object e,
    ) {
      if (mounted) setState(() => temporary = true);
    });
  }

  void showTab(int index) {
    setState(() => tab = index);
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  void tell(String text) {
    final messages = ScaffoldMessenger.of(context);
    messages.clearSnackBars();
    messages.showSnackBar(
      SnackBar(
        content: Text(text),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> edit({Booking? old, Span? slot}) async {
    final before = catalog;
    final result = await showDialog<Object>(
      context: context,
      builder: (_) => BookingEditor(p, member, previous: old, slot: slot),
    );
    if (!mounted || result == null) return;
    if (before != catalog &&
        (old?.course != null ||
            (result is Booking && p.conflict(result, editing: old) != null))) {
      tell('The timetable changed. Review the class and try again.');
      return;
    }
    update(() {
      if (old != null) {
        p.revise(old, result is Booking ? result : null);
      } else if (result is Booking) {
        p.entries.add(result);
      }
      if (result is Booking) {
        p.day = result.day;
      }
    });
    if (result is Booking && result.session && old == null) {
      showTab(2);
      tell('Weekly session saved');
    }
  }

  Future<void> copyInvite(Booking b) async {
    final text = p.invite(b);
    try {
      await Clipboard.setData(ClipboardData(text: text));
      if (mounted) tell('Invite copied');
    } catch (_) {
      if (mounted) {
        await showDialog<void>(
          context: context,
          builder: (_) => FormBox('Copy invite', [SelectableText(text)]),
        );
      }
    }
  }

  Future<void> classmates() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) {
          Future<void> rename(int id) async {
            final name = await showDialog<String>(
              context: ctx,
              builder: (_) => NameEditor(p, id),
            );
            if (!ctx.mounted || !mounted || name == null) return;
            update(() => p.names[id] = name);
            refresh(() {});
          }

          return FormBox('Classmates', [
            Text(
              'Choose a person to view their week. These personal labels only appear in your planner. Chats use verified profile nicknames.',
              style: type(14, weight: 500, color: secondary),
            ),
            gap(12),
            for (final id in p.names.keys)
              Row(
                children: [
                  Face(id, p.names[id]!),
                  space(10),
                  Expanded(
                    child: InkWell(
                      onTap: () {
                        Navigator.pop(ctx);
                        member = id;
                        showTab(1);
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Text(
                          '${p.names[id]}${id == 0 ? ' (you)' : ''}${p.links[id] == null || p.links[id]!.section == p.names[id] ? "" : " · ${p.links[id]!.section}"}',
                          style: type(15),
                        ),
                      ),
                    ),
                  ),
                  if (id != 0 || widget.account == null)
                    IconButton(
                      tooltip: 'Rename ${p.names[id]}',
                      onPressed: () => rename(id),
                      icon: const Icon(Icons.edit_outlined, size: 20),
                    ),
                  if (id != 0)
                    IconButton(
                      tooltip: 'Remove ${p.names[id]}',
                      onPressed: () async {
                        final ok = await confirm(
                          ctx,
                          'Remove ${p.names[id]}?',
                          'Their classes will be deleted and their name removed from sessions.',
                          'Remove',
                        );
                        if (ok && mounted && ctx.mounted) {
                          update(() {
                            p.removePerson(id);
                            if (member == id) member = 0;
                          });
                          refresh(() {});
                        }
                      },
                      icon: const Icon(
                        Icons.remove_circle_outline,
                        size: 20,
                        color: warning,
                      ),
                    ),
                ],
              ),
            gap(14),
            FilledButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                chooseSection(null);
              },
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add classmate'),
            ),
          ]);
        },
      ),
    );
  }

  Future<void> logout() async {
    final pending = widget.account;
    if (pending != null) {
      await pending.flush();
      if (!mounted) return;
      if (pending.unsaved &&
          !await confirm(
            context,
            'Unsaved changes',
            'Sign out and discard edits that have not reached the server?',
            'Sign out',
          )) {
        return;
      }
    }
    await api.signOut();
  }

  Future<void> syncAction() async {
    final account = widget.account!;
    if (!account.conflict) {
      if (account.unsaved) {
        await account.flush();
      } else {
        await account.check();
      }
      return;
    }
    if (account.unsaved &&
        !await confirm(
          context,
          'Load saved week?',
          'This discards your unsynced edits and loads the latest saved timetable.',
          'Reload',
        )) {
      return;
    }
    try {
      await widget.reload!();
    } catch (_) {
      if (mounted) tell('Unable to reload. Try again.');
    }
  }

  Future<void> options(String action) async {
    if (action == 'logout') {
      await logout();
      return;
    }
    if (action == 'people') {
      await classmates();
      return;
    }
    if (action == 'about') {
      await showDialog<void>(
        context: context,
        builder: (_) => FormBox('About UniSync', [
          Text(
            'Plan recurring study sessions in Pakistan time. The planner checks 8 AM to 6 PM. Dots under each day count matching breaks, up to three. Empty timetable space counts as free.',
            style: type(14, weight: 500),
          ),
          gap(14),
          Text(
            'Your planner syncs to your phone account. Campus lets you share busy hours. Chats use your original profile nickname.',
            style: type(14, weight: 500),
          ),
          gap(14),
          Text(
            'The sample week uses fictional classmates. UniSync is an independent student project.',
            style: type(13, color: secondary),
          ),
        ]),
      );
      return;
    }
    final fresh = action == 'fresh';
    final ok = await confirm(
      context,
      fresh ? 'Start fresh?' : 'Load sample week?',
      'This replaces the people, classes, sessions, grades and deadlines in your account planner on every device. Chats and friends stay unchanged.',
      fresh ? 'Start fresh' : 'Load sample',
    );
    if (!mounted || !ok) return;
    update(() {
      p = fresh ? Planner.empty(p.names[0]!) : Planner.example();
      if (api.signedIn) p.names[0] = api.handle!;
      member = 0;
      stale.clear();
    });
    showTab(fresh ? 1 : 0);
  }

  Widget navigation(bool wide) => Row(
    mainAxisSize: wide ? MainAxisSize.min : MainAxisSize.max,
    children: [
      for (int i = 0; i < pages.length; i++)
        if (wide)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: TextButton.icon(
              onPressed: () => showTab(i),
              icon: Icon(icons[i], size: 21),
              label: Text(pages[i]),
              style: TextButton.styleFrom(
                foregroundColor: i == tab ? paper : secondary,
                backgroundColor: i == tab ? brown : Colors.transparent,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 15,
                ),
              ),
            ),
          )
        else
          Expanded(
            child: Semantics(
              selected: tab == i,
              button: true,
              child: InkWell(
                onTap: () => showTab(i),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedContainer(
                        duration: motion(context, 190),
                        padding: const EdgeInsets.symmetric(
                          vertical: 4,
                          horizontal: 14,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: curve(30),
                          color: tab == i ? brown : Colors.transparent,
                        ),
                        child: Icon(
                          icons[i],
                          color: tab == i ? paper : secondary,
                          size: 22,
                        ),
                      ),
                      gap(3),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          pages[i],
                          style: type(
                            12,
                            color: tab == i ? brown : secondary,
                            weight: tab == i ? 800 : 600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
    ],
  );
  Widget header(bool wide) => Row(
    children: [
      const Expanded(
        flex: 3,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Brand(),
        ),
      ),
      if (wide)
        Expanded(
          flex: 10,
          child: FittedBox(fit: BoxFit.scaleDown, child: navigation(true)),
        ),
      Expanded(
        flex: 3,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: PopupMenuButton<String>(
            tooltip: 'Workspace options',
            onSelected: options,
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'people', child: Text('Classmates')),
              const PopupMenuItem(value: 'about', child: Text('How it works')),
              if (api.signedIn)
                const PopupMenuItem(value: 'logout', child: Text('Sign out')),
              const PopupMenuDivider(),
              const PopupMenuItem(value: 'fresh', child: Text('Start fresh')),
              const PopupMenuItem(
                value: 'sample',
                child: Text('Load sample week'),
              ),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Text(
                    api.signedIn
                        ? '@${api.handle}'
                        : p.demo
                        ? 'Demo week'
                        : 'My week',
                    style: type(13, color: secondary),
                  ),
                  space(9),
                  Face(0, p.names[0]!, size: 34),
                  space(2),
                  const Icon(
                    Icons.expand_more_rounded,
                    size: 18,
                    color: secondary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ],
  );

  Widget title(String text, [Widget? trailing]) => Row(
    children: [
      Expanded(
        child: FittedBox(
          alignment: Alignment.centerLeft,
          fit: BoxFit.scaleDown,
          child: Text(text, style: heading(36)),
        ),
      ),
      if (trailing != null) ...[space(8), trailing],
    ],
  );
  Widget lengthPicker() => PopupMenuButton<int>(
    tooltip: 'Minimum free time',
    initialValue: p.minimum,
    onSelected: (v) => update(() => p.minimum = v),
    itemBuilder: (_) => [
      for (final m in [30, 45, 60, 90, 120])
        PopupMenuItem(
          value: m,
          child: Text('At least $m min', style: type(14)),
        ),
    ],
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: paper,
        borderRadius: curve(22),
        border: Border.all(color: rule),
      ),
      child: Row(
        children: [
          const Icon(Icons.schedule_rounded, size: 17, color: brown),
          space(6),
          Text('${p.minimum} min', style: type(13, color: brown, weight: 800)),
          space(4),
          const Icon(Icons.keyboard_arrow_down_rounded, size: 17, color: brown),
        ],
      ),
    ),
  );
  Widget days({bool dots = true}) =>
      Days(p, (i) => update(() => p.day = i), showMatches: dots);

  Widget finder(bool wide) {
    final free = p.free(p.day);
    final best = free.isEmpty
        ? null
        : free.reduce((a, b) => a.minutes >= b.minutes ? a : b);
    final others = free.where((b) => b != best).toList();
    final availability = Availability(
      p,
      free,
      (id) => update(() {
        if (!p.selected.remove(id)) p.selected.add(id);
      }),
      classmates,
      add: () => chooseSection(null),
      view: (id) {
        member = id;
        showTab(1);
      },
    );
    final missing = p.selected.where((id) => !p.hasWeek(id)).toList();
    final hero = MatchCard(
      p,
      best,
      () => best == null
          ? update(() => p.day = (p.day + 1) % 7)
          : edit(slot: best),
    );
    final more = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (others.isNotEmpty) ...[
          gap(21),
          Text('Other free times', style: heading(23)),
          gap(11),
          for (final span in others)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Panel(
                pad: 0,
                child: ListTile(
                  onTap: () => edit(slot: span),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 4,
                  ),
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: pressed,
                      borderRadius: curve(12),
                    ),
                    child: const Icon(
                      Icons.access_time_rounded,
                      color: accent,
                      size: 22,
                    ),
                  ),
                  title: Text(span.label, style: type(16, weight: 800)),
                  subtitle: Text(
                    lengthLabel(span.minutes),
                    style: type(13, color: secondary, weight: 500),
                  ),
                  trailing: const Icon(
                    Icons.add_circle_outline_rounded,
                    color: accent,
                  ),
                ),
              ),
            ),
        ],
        gap(10),
        Text(
          'Weekly availability  ·  8 AM to 6 PM  ·  PKT',
          textAlign: TextAlign.center,
          style: type(12, color: secondary, weight: 600),
        ),
      ],
    );
    final fresh = missing.isNotEmpty;
    final start = fresh
        ? Cover(
            desk: true,
            padding: wide ? 27 : 21,
            fraction: wide ? .61 : .67,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Kicker('FAST ISLAMABAD', Icons.account_balance_outlined),
                gap(wide ? 22 : 16),
                Text(
                  missing.first == 0
                      ? 'Build your week'
                      : 'Add ${p.names[missing.first]}’s week',
                  style: heading(wide ? 37 : 30, color: paper),
                ),
                gap(9),
                Text(
                  'Choose a section to load classes, rooms and free time.',
                  style: type(14, color: paper, weight: 500),
                ),
                gap(22),
                CoverButton(
                  waitingForSheet
                      ? 'Loading classes…'
                      : catalog == null
                      ? 'Open timetable'
                      : 'Choose section',
                  () {
                    member = missing.first;
                    if (catalog != null) {
                      chooseSection(member);
                    } else {
                      showTab(1);
                    }
                  },
                ),
              ],
            ),
          )
        : hero;
    final intro = fresh && catalog != null
        ? Padding(
            padding: const EdgeInsets.only(top: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.calendar_month_outlined,
                  size: 16,
                  color: secondary,
                ),
                space(6),
                Flexible(
                  child: Text(
                    '${catalog!.term}  ·  ${catalog!.sections.length} sections available',
                    style: type(13, color: secondary, weight: 600),
                  ),
                ),
              ],
            ),
          )
        : const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        title('Find time', lengthPicker()),
        gap(wide ? 22 : 16),
        if (!fresh) ...[days(), gap(wide ? 22 : 17)],
        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [start, if (!fresh) more, intro],
                ),
              ),
              space(24),
              Expanded(child: availability),
            ],
          )
        else ...[
          start,
          gap(18),
          availability,
          if (!fresh) more,
          intro,
        ],
      ],
    );
  }

  Widget empty(String text, IconData icon, String label, VoidCallback action) =>
      Panel(
        child: Column(
          children: [
            gap(12),
            Icon(icon, color: accent, size: 38),
            gap(10),
            Text(
              text,
              textAlign: TextAlign.center,
              style: type(15, weight: 600),
            ),
            gap(12),
            TextButton(onPressed: action, child: Text(label)),
            gap(6),
          ],
        ),
      );
  Widget bookingRow(Booking b) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Panel(
      pad: 14,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 79,
                padding: const EdgeInsets.only(right: 10, top: 4, bottom: 4),
                decoration: BoxDecoration(
                  border: Border(
                    right: BorderSide(
                      color: b.session ? busyFill : tan,
                      width: 2.5,
                    ),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(clock(b.start), style: type(14, weight: 800)),
                    ),
                    gap(7),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        clock(b.end),
                        style: type(13, color: secondary, weight: 600),
                      ),
                    ),
                  ],
                ),
              ),
              space(13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(b.title, style: type(17, weight: 800)),
                    gap(3),
                    if (b.room.isNotEmpty)
                      Row(
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            size: 15,
                            color: accent,
                          ),
                          space(3),
                          Expanded(
                            child: Text(
                              b.room,
                              style: type(13, color: accent, weight: 700),
                            ),
                          ),
                        ],
                      ),
                    if (b.course != null) gap(3),
                    if (b.course != null)
                      Text(
                        p.links[member]?.customized.contains(b.course) == true
                            ? 'Personal edit'
                            : [
                                b.course!.split('|').first,
                                if (b.course!.split('|').last.isNotEmpty)
                                  b.course!.split('|').last,
                              ].join(' · '),
                        style: type(12, color: secondary, weight: 500),
                      ),
                    if (p.conflict(b, editing: b) != null)
                      Text(
                        'Overlaps another entry',
                        style: type(12, color: warning),
                      ),
                  ],
                ),
              ),
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minHeight: 44, minWidth: 36),
                tooltip: 'Edit ${b.title}',
                onPressed: () => edit(old: b),
                icon: const Icon(Icons.edit_outlined, color: brown, size: 20),
              ),
            ],
          ),
          if (b.session) ...[
            gap(12),
            const Divider(height: 1, color: rule),
            gap(6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    b.members.map((id) => p.names[id]).join(', '),
                    style: type(13, color: secondary),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => copyInvite(b),
                  icon: const Icon(Icons.copy_rounded, size: 17),
                  label: const Text('Copy invite'),
                ),
              ],
            ),
          ],
        ],
      ),
    ),
  );

  Future<void> importClasses() async {
    final classes = await showDialog<List<Booking>>(
      context: context,
      builder: (_) => ImportDialog(p, member, api),
    );
    if (!mounted || classes == null || classes.isEmpty) return;
    if (classes.any((b) => p.conflict(b) != null)) {
      tell('The timetable changed. Review the import again.');
      return;
    }
    update(() {
      p.entries.addAll(classes);
      p.day = classes.first.day;
    });
    tell(
      'Added ${classes.length} weekly ${classes.length == 1 ? "class" : "classes"}',
    );
  }

  Widget timetable() {
    final entries = p.forMember(member, p.day);
    final wide = MediaQuery.sizeOf(context).width >= 860;
    final controls = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        title(
          'Timetable',
          TextButton.icon(
            onPressed: classmates,
            icon: const Icon(Icons.manage_accounts_outlined, size: 19),
            label: const Text('Manage'),
          ),
        ),
        gap(12),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final id in p.names.keys)
              ChoiceChip(
                selected: member == id,
                avatar: Face(id, p.names[id]!, size: 24),
                showCheckmark: false,
                label: Text(
                  id == 0 ? 'You' : p.names[id]!,
                  overflow: TextOverflow.ellipsis,
                  style: type(
                    13,
                    weight: 800,
                    color: member == id ? paper : ink,
                  ),
                ),
                backgroundColor: paper,
                selectedColor: brown,
                side: BorderSide(color: member == id ? brown : rule),
                onSelected: (_) => setState(() => member = id),
              ),
          ],
        ),
        gap(12),
        ScheduleCard(
          p,
          member,
          catalog,
          busy: syncing || waitingForSheet,
          report: stale.contains(member)
              ? 'Section or course missing. Your last week is saved. Review your choices.'
              : sheetStatus,
          onSection: () => chooseSection(member),
          onCourses: chooseCourses,
          onRefresh: online ? refreshSheet : null,
        ),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          children: [
            TextButton.icon(
              onPressed: waitingForSheet ? null : () => chooseSection(null),
              icon: const Icon(Icons.person_add_alt_outlined, size: 18),
              label: const Text('Add classmate'),
            ),
            TextButton.icon(
              onPressed: importClasses,
              icon: const Icon(Icons.playlist_add_rounded, size: 18),
              label: const Text('Import classes'),
            ),
          ],
        ),
      ],
    );
    final schedule = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        gap(wide ? 0 : 6),
        days(dots: false),
        gap(16),
        Row(
          children: [
            Expanded(child: Text(weekdays[p.day], style: heading(25))),
            FilledButton.icon(
              onPressed: () => edit(),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add class'),
            ),
          ],
        ),
        gap(14),
        if (p.hasWeek(member)) ...[FreeTimes(p, member), gap(12)],
        if (member != 0 && p.hasWeek(member)) ...[
          OutlinedButton.icon(
            onPressed: () {
              update(() => p.compareWith(member));
              showTab(0);
            },
            icon: const Icon(Icons.compare_arrows),
            label: const Text('Compare with me'),
          ),
          gap(10),
        ],
        if (entries.isEmpty)
          empty(
            'Nothing scheduled for ${p.names[member]} on ${weekdays[p.day]}.',
            Icons.calendar_today_outlined,
            'Find a shared break',
            () => showTab(0),
          )
        else
          ...entries.map(bookingRow),
        gap(12),
        Text(
          'Classes and sessions repeat every week.',
          textAlign: TextAlign.center,
          style: type(13, color: secondary, weight: 500),
        ),
      ],
    );
    if (wide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 9, child: controls),
          space(30),
          Expanded(flex: 12, child: schedule),
        ],
      );
    }
    return Column(children: [controls, schedule]);
  }

  Widget sessions() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        title(
          'Sessions',
          TextButton.icon(
            onPressed: () => showTab(0),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Plan session'),
          ),
        ),
        gap(9),
        Text(
          'Weekly study plans saved to your account.',
          style: type(14, color: secondary, weight: 500),
        ),
        gap(20),
        if (!p.entries.any((b) => b.session))
          empty(
            'Your study sessions will appear here.',
            Icons.event_available_rounded,
            'Find a time',
            () => showTab(0),
          ),
        for (int d = 0; d < 7; d++)
          if (p.entries.any((b) => b.day == d && b.session)) ...[
            Text(weekdays[d], style: type(18, weight: 800)),
            gap(10),
            ...p.forMember(0, d).where((b) => b.session).map(bookingRow),
            gap(10),
          ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 860;
    final inset = wide
        ? 32.0
        : MediaQuery.sizeOf(context).width < 360
        ? 13.0
        : 20.0;
    final width = wide ? 1160.0 : 610.0;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Container(
              decoration: const BoxDecoration(
                color: beige,
                border: Border(bottom: BorderSide(color: rule)),
              ),
              alignment: Alignment.center,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: width),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: inset,
                    vertical: wide ? 15 : 9,
                  ),
                  child: header(wide),
                ),
              ),
            ),
            if (widget.account case final active?)
              ListenableBuilder(
                listenable: active,
                builder: (_, _) => active.problem == null
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                active.problem!,
                                style: type(13, color: warning),
                              ),
                            ),
                            TextButton(
                              onPressed: syncAction,
                              child: Text(active.conflict ? 'Reload' : 'Retry'),
                            ),
                          ],
                        ),
                      ),
              ),
            if (temporary)
              Padding(
                padding: const EdgeInsets.all(10),
                child: Text(
                  'Local storage unavailable. Changes will last only for this visit.',
                  style: type(13, color: warning),
                ),
              ),
            Expanded(
              child: SingleChildScrollView(
                controller: scroll,
                child: Center(
                  child: Container(
                    constraints: BoxConstraints(
                      maxWidth: wide && tab > 1 ? 720 : width,
                    ),
                    padding: EdgeInsets.fromLTRB(
                      inset,
                      wide ? 30 : 20,
                      inset,
                      28,
                    ),
                    child: TweenAnimationBuilder<double>(
                      key: ValueKey(tab),
                      duration: motion(context, 250),
                      curve: Curves.easeOutCubic,
                      tween: Tween(begin: 0, end: 1),
                      builder: (_, v, child) => Transform.translate(
                        offset: Offset(0, (1 - v) * 10),
                        child: Opacity(opacity: .45 + .55 * v, child: child),
                      ),
                      child: switch (tab) {
                        0 => finder(wide),
                        1 => timetable(),
                        2 => sessions(),
                        3 => StudyPage(p, update),
                        4 => ChatsPage(api, () => showTab(5)),
                        _ => CampusPage(api, p, onSignOut: logout),
                      },
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: wide
          ? null
          : DecoratedBox(
              decoration: const BoxDecoration(
                color: paper,
                boxShadow: [navigationShadow],
                border: Border(top: BorderSide(color: rule)),
              ),
              child: SafeArea(top: false, child: navigation(false)),
            ),
    );
  }
}
