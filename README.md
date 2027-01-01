# UniSync

Choose your FAST Islamabad section and a classmate’s section. See the rooms, class times and breaks in each timetable, then find a time you both have free. UniSync is an independent Flutter project. You can compare sections on one device without an account, invitations or chat.

<p align="center">
  <img width="24%" src="docs/screens/sections.png" alt="Choosing batch, programme and section">
  <img width="24%" src="docs/screens/timetable.png" alt="A classmate’s schedule with free times and rooms">
  <img width="24%" src="docs/screens/finder.png" alt="Comparing two sections to find a shared break">
  <img width="24%" src="docs/screens/study.png" alt="Example assignments, exams and study slots">
</p>

## Compare two timetables

1. Open **Find time → Choose section**. Pick your batch, programme and section. If your batch has split labs, pick your lab section. Its shared lectures are included.
2. Tap **Add classmate** and select their section. A nickname is optional. This creates a local timetable. No invitation or notification is sent.
3. Tap a weekday to see classes, rooms and gaps from 8 AM to 6 PM in Pakistan time. Choose **Compare with me** for the times you both have free. **Find time** lets you select more classmates or change the minimum break.
4. Choose **Plan session** to reserve a weekly slot on this device. **Sessions → Copy invite** copies its details if you want to share them.

For example, the Fall 2026 sheet gives **2025 SE-A** a Monday Data St class in **C-603** from **8:30 to 9:50 AM**. Comparing SE-A with SE-B gives a shared break from **3:50 to 6 PM**. The first three screenshots use this timetable. Study data is fictional.

### Adjust a personal schedule

- In **Timetable**, select a person and open **Courses**. Clear the courses they aren't taking. **Add courses** starts with repeats. Turn off **Repeat courses only** to search another section or include a tutorial. Press **Save courses** and check for clashes.
- Tap a class pencil to change a room, day, time or title, or remove a meeting. This keeps that person’s version of the entire course through refreshes. Choose **Courses → Restore from sheet** to resume automatic updates for that course. Personal entries and other people’s schedules remain separate.
- **Change section** asks before replacing imported courses and their edits. Manually added entries and sessions stay. **Manage** renames or removes local classmates.

Availability is an estimate based on classes and saved sessions. Confirm plans with the person. The app cannot see attendance, live location, grades or individual registration on the university system.

## Timetable source and refresh

UniSync reads the [FAST Islamabad Computing timetable](https://docs.google.com/spreadsheets/d/1vlTuotLw34fedME3gNQj09cZw-todVomxAiu5P1wZ6Q/edit) in read-only mode. This link identifies the Fall 2026 sheet. The importer uses the BS programme and batch colour legend, weekday grids, merged slots and room notes. Verify electives, unusual entries and date-specific changes with the university. Repeat, tutorial and rescheduled listings are opt-in. Every saved meeting recurs weekly.

Native Flutter builds read the public sheet directly. Connected web builds read it through a same-origin relay that caches the index and day tabs for up to 15 minutes. Both refresh at launch, every 30 minutes while open and on resume if at least 15 minutes have passed. Use the refresh icon in **Timetable** to check sooner. Failed downloads keep the previous timetable. Check the displayed term and review any missing section or course before relying on the schedule.

If the university publishes a new file in the same layout, pass its Google Sheets ID with `--dart-define=UNISYNC_SHEET_ID=...` to Flutter, set `UNISYNC_SHEET_ID` on the web server to the same value, and regenerate any offline copy with `dart run -DUNISYNC_SHEET_ID=... tool/refresh_sheet.dart`. Choose your section again to approve a change of source or term.

## Run locally

The development environment uses Flutter 3.50.4 and Dart 3.14.4.

```sh
git clone https://github.com/muhammadzaid-ses/UniSync.git
cd UniSync
flutter pub get
dart run tool/refresh_sheet.dart
flutter run -d chrome
```

This creates an offline web build with a snapshot of the public sheet. Run the Dart command again before rebuilding to update it. The generated JSON stays outside Git. For live web refresh, follow **Run the connected pilot** below. For a phone or emulator, use the device ID from `flutter devices` instead of `chrome`. Native builds can also fetch on first launch without an embedded copy. iOS builds require a Mac with Xcode and signing configured for your device.

### Enter classes manually

In **Timetable**, select a person and choose **Add class** or **Import classes**. A job, commute or any recurring commitment can also count as a class. Paste one entry per line, including any section in the course name and an optional room after the vertical bar.

```text
Mon 08:30-10:00 Data Structures (SE-A) | C-301
Wednesday 01:00 PM-02:30 PM Algebra | A-203
```

Use 24-hour times or give AM/PM for both times. Review each row before saving. The importer flags time conflicts and incomplete ranges. You can correct the text without rescanning.

Weekly searches cover 8 AM to 6 PM in Pakistan time. Unrecorded hours count as free. The planner sorts and merges busy intervals and returns gaps that meet the selected minimum in O(n log n) time. Adjacent classes are allowed. The longest gap wins, with earlier gaps winning ties.

### Plan study time

Assignments and exams use one-off dates in Pakistan time. UniSync suggests distinct 45-minute slots in deadline order across the next seven days, excluding your classes and sessions. Suggestions do not reserve time. An exam deadline is a single point in time. Add any recurring commitment separately.

In **Study → Courses**, enter credit hours, grade points and attendance targets. Blank grades are excluded from GPA. For example, a three-credit 4.0 and a one-credit 2.0 average to 3.5. The attendance estimate shows how many consecutive classes you need to attend to reach your target, or how many absences still keep you at it. Check official records before relying on these estimates.

## Run the connected pilot

The Python server provides live web timetable refresh, the Campus tab and optional screenshot recognition. Install Python 3.12 and Tesseract with English language data. From the project root, run these commands in a POSIX shell.

```sh
python3 -m venv .venv
. .venv/bin/activate
python -m pip install -r server/requirements.txt
flutter pub get
flutter build web --no-web-resources-cdn --dart-define=UNISYNC_API=/api
python -m uvicorn server.app:app --host 127.0.0.1 --port 8000
```

Open [the local pilot](http://127.0.0.1:8000). The web client and server share one origin. For native clients, supply a full HTTPS address ending in `/api` through the same build flag. Without the flag, web builds use the embedded snapshot, native sheet refresh stays enabled, and Campus and screenshot controls stay hidden.

| Feature | How to try it |
| --- | --- |
| Screenshot import | Choose **Timetable → Import classes → Read screenshot**. Crop a PNG or JPEG to rows of text first. The scanner accepts up to 5 MB and 12 megapixels. Dense grids may need manual correction. |
| Friends | Create two test accounts in separate browser profiles. Generate an invite in one and enter it in the other. Each code works once for 15 minutes. |
| Shared time | Select **Share busy hours**. A friend can refresh, select your name and compare your last shared week with their own. Update the snapshot after changes. Use **Stop sharing** or remove a friend to revoke future access. |
| Campus board | Publish and reply in Market, Lost & found, Events or Communities. All signed-in accounts on that server can read these posts. Authors can remove their messages. |
| Optional study tutor | Run a local Ollama model on the server at port 11434 and set `UNISYNC_TUTOR_MODEL` to its installed name before starting the API. Only the question is sent to that model. With no model configured, the Tutor tab stays hidden. |

### Privacy and limits

- Local preferences contain the planner, deadlines, grades, local section choices and nicknames. They persist after campus sign-out. Anyone using the same browser profile or device may see them. Clearing storage can erase them. If storage is blocked, changes last only for that visit.
- Shared snapshots include only weekday, start and end times for your own commitments. A friend may retain information they have already seen. Local resets and sign-out leave server data intact. Stop sharing before resetting a schedule.
- Screenshot recognition sends the selected file to the configured server after confirmation. The server processes it in memory. Crop out names and IDs. Tesseract reads English rows, and the app requires review before saving.
- Campus sign-in is for a private pilot. Use fictional test accounts and unique test passwords. Login tokens are kept in memory and expire after 12 hours. The default database is `campus.sqlite3`. Set `UNISYNC_DATABASE` to change its path. Keep it outside the web directory.
- Keep the server private. Public rollout still needs verified membership, account recovery and deletion, moderation, operational limits and backups. The board is for notices and replies. There are no payments or push notifications.

## Check the build

```sh
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test --dart-define=UNISYNC_API=http://localhost:8000/api
python -m unittest discover -s server -v
```

The Flutter tests use a mock transport for the connected screen. Server tests use temporary databases, real OCR and a simulated study model.

For a single-file offline demo, build **without** the server flag and run the packaging script. Open the resulting file in recent Chrome or Edge.

```sh
dart run tool/refresh_sheet.dart
flutter build web --no-web-resources-cdn
python3 tool/pack_preview.py
```

## Code map

| Path | Responsibility |
| --- | --- |
| [lib/fast_sheet.dart](lib/fast_sheet.dart) and [lib/catalog.dart](lib/catalog.dart) | FAST grid parsing, batch and section matching and course selection |
| [lib/sheet_service.dart](lib/sheet_service.dart) and [server/sheets.py](server/sheets.py) | Sheet downloads, device cache and browser relay |
| [lib/section_widgets.dart](lib/section_widgets.dart) | Section picker, course changes and free times |
| [lib/planner.dart](lib/planner.dart) | Weekly intervals, personal study slots, conflict detection and persistence |
| [lib/importer.dart](lib/importer.dart) | Parse and validate timetable rows |
| [lib/study.dart](lib/study.dart) and [lib/academics.dart](lib/academics.dart) | Assignments, exams, GPA and attendance |
| [lib/campus_page.dart](lib/campus_page.dart) and [lib/api.dart](lib/api.dart) | Account, friends, board and tutor screens |
| [lib/main.dart](lib/main.dart) and [lib/widgets.dart](lib/widgets.dart) | Navigation, forms, schedule charts and styling |
| [lib/campus.dart](lib/campus.dart) | Animated campus skyline |
| [server](server) | FastAPI, SQLite, Tesseract and optional local model integration |
| [test](test) | Model and widget tests |

See [the pilot plan](PRODUCT.md) and [Manrope’s font license](assets/OFL.txt).
