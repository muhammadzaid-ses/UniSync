# UniSync

Find a shared break between lectures, plan a study session and see what’s due next. UniSync is a Flutter planner for students in different class sections, built for a first pilot at FAST Islamabad.

<p align="center">
  <img width="24%" src="docs/screens/finder.png" alt="Group availability and best common break">
  <img width="24%" src="docs/screens/review.png" alt="Checking classes recognized in a screenshot">
  <img width="24%" src="docs/screens/study.png" alt="Upcoming assignments, exams and study slots">
  <img width="24%" src="docs/screens/courses.png" alt="Credit-weighted GPA and attendance targets">
</p>

These are screenshots of the connected web build using fictional course data. UniSync is an independent student project.

## Run the offline planner

The development environment uses Flutter 3.50.4 and Dart 3.14.4. From a terminal with Flutter installed, run the following.

```sh
git clone https://github.com/muhammadzaid-ses/UniSync.git
cd UniSync
flutter pub get
flutter run -d chrome
```

For a connected Android phone or emulator, use the device ID from `flutter devices`. iOS development requires a Mac with Xcode and signing configured for your device.

### Try the example group

1. Open **Find time** on Monday with the 60-minute filter. The group has two breaks, 11:30 AM to 1 PM and 3 to 4 PM.
2. Tap Ali to leave him out. The first break now starts at 10:30 AM. Tap him again to include him.
3. Select **Plan session**, enter a name and place, then save. This blocks the booked time for the participants.
4. Choose **Sessions → Copy invite** to get text you can paste into a group chat. The app never sends it automatically.
5. Open **Study** to check suggested study times. Under **Courses**, try marking a class present or absent.

### Use your own timetable

**Demo week → Start fresh** replaces all local classes, group members, sessions and academic records. Your display name stays. Choose **Manage** to rename yourself or add a classmate.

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

The optional Python server adds the Campus tab and timetable screenshot recognition. Install Python 3.12 and Tesseract with English language data. From the project root, run these commands in a POSIX shell.

```sh
python3 -m venv .venv
. .venv/bin/activate
python -m pip install -r server/requirements.txt
flutter pub get
flutter build web --no-web-resources-cdn --dart-define=UNISYNC_API=/api
python -m uvicorn server.app:app --host 127.0.0.1 --port 8000
```

Open [the local pilot](http://127.0.0.1:8000). The web client and server share one origin. For native clients, supply a full HTTPS address ending in `/api` through the same build flag. Without the flag, the app stays offline and hides the Campus and screenshot controls.

| Feature | How to try it |
| --- | --- |
| Screenshot import | Choose **Timetable → Import classes → Read screenshot**. Crop a PNG or JPEG to rows of text first. The scanner accepts up to 5 MB and 12 megapixels. Dense grids may need manual correction. |
| Friends | Create two test accounts in separate browser profiles. Generate an invite in one and enter it in the other. Each code works once for 15 minutes. |
| Shared time | Select **Share busy hours**. A friend can refresh, select your name and compare your last shared week with their own. Update the snapshot after changes. Use **Stop sharing** or remove a friend to revoke future access. |
| Campus board | Publish and reply in Market, Lost & found, Events or Communities. All signed-in accounts on that server can read these posts. Authors can remove their messages. |
| Optional study tutor | Run a local Ollama model on the server at port 11434 and set `UNISYNC_TUTOR_MODEL` to its installed name before starting the API. Only the question is sent to that model. With no model configured, the Tutor tab stays hidden. |

### Privacy and limits

- Local preferences contain the planner, deadlines, grades and manually entered group. They persist after campus sign-out. Anyone using the same browser profile or device may see them. Clearing storage can erase them. If storage is blocked, changes last only for that visit.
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
flutter build web --no-web-resources-cdn
python3 tool/pack_preview.py
```

## Code map

| Path | Responsibility |
| --- | --- |
| [lib/planner.dart](lib/planner.dart) | Weekly intervals, personal study slots, conflict detection and persistence |
| [lib/importer.dart](lib/importer.dart) | Parse and validate timetable rows |
| [lib/study.dart](lib/study.dart) and [lib/academics.dart](lib/academics.dart) | Assignments, exams, GPA and attendance |
| [lib/campus_page.dart](lib/campus_page.dart) and [lib/api.dart](lib/api.dart) | Account, friends, board and tutor screens |
| [lib/main.dart](lib/main.dart) and [lib/widgets.dart](lib/widgets.dart) | Navigation, forms, schedule charts and styling |
| [lib/campus.dart](lib/campus.dart) | Animated campus skyline |
| [server](server) | FastAPI, SQLite, Tesseract and optional local model integration |
| [test](test) | Model and widget tests |

See [the pilot plan](PRODUCT.md) and [Manrope’s font license](assets/OFL.txt).
