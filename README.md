<p align="center">
  <img src="web/icons/Icon-192.png" width="68" alt="UniSync app icon">
</p>

# UniSync

**Find a break between classes at FAST Islamabad.** Pick your section and a classmate’s section to see both weekly schedules, compare free time, and plan a study session. Everything in the local planner works without an account. Adding a classmate creates a timetable on your device and sends no invitation.

<!-- begin build -->

**App version** `0.1.0+1` · **Dart SDK** `>=3.13.0 <4.0.0`

<!-- end build -->

[Quick start](#run-locally) · [Personal timetables](#adjust-a-personal-schedule) · [Connected web app](#run-the-connected-pilot) · [API](#api-reference) · [Tests](#check-the-build) · [Maintaining this README](#keeping-the-documentation-current)

<p align="center">
  <img width="24%" src="docs/screens/start.png" alt="Starting a week from the university sheet">
  <img width="24%" src="docs/screens/sections.png" alt="Choosing 2025 Software Engineering section A">
  <img width="24%" src="docs/screens/timetable.png" alt="2025 SE-B timetable showing free periods, times and rooms">
  <img width="24%" src="docs/screens/finder.png" alt="Two schedules with a common afternoon break">
</p>

These are captures of the connected Flutter build. The example uses the Fall 2026 Computing sheet. UniSync is an independent student project.

## Choose a build

| Capability | Standalone web | Native Flutter | Connected web |
| --- | --- | --- | --- |
| Section lookup | Embedded snapshot | Direct sheet refresh and cache | Same-origin sheet relay and cache |
| Local changes, study tools and sessions | Yes | Yes | Yes |
| Text import | Yes | Yes | Yes |
| Screenshot recognition, friends and Campus | Unavailable | With an API address | With the Python server |
| Network required | Only to prepare the snapshot | For live updates and server actions | For loading the site and server actions |

Use **My week → Load sample week** for fictional classes, deadlines and GPA data. Loading a sample or choosing **Start fresh** replaces the current local planner after confirmation. Use a separate browser profile if you already have a timetable you want to keep.

## Compare two timetables

1. Open **Find time → Choose section**. Pick your batch, programme and section. If your batch has split labs, pick your lab section. Its shared lectures are included.
2. Tap **Add classmate** and select their section. A nickname is optional. This creates a local timetable. No invitation or notification is sent.
3. Tap a weekday to see classes, rooms and gaps from 8 AM to 6 PM in Pakistan time. Choose **Compare with me** for the times you both have free. **Find time** lets you select more classmates or change the minimum break.
4. Choose **Plan session** to reserve a weekly slot on this device. **Sessions → Copy invite** copies its details if you want to share them.

For example, the Fall 2026 sheet gives **2025 SE-A** a Monday Data St class in **C-603** from **8:30 to 9:50 AM**. Comparing SE-A with SE-B gives a shared break from **3:50 to 6 PM**. In the chart, dark brown blocks are busy periods and light brown blocks show shared breaks. The dots under each day indicate up to three matching breaks.

![Desktop comparison for two sections](docs/screens/wide.png)

### Adjust a personal schedule

- In **Timetable**, select a person and open **Courses**. Clear the courses they aren't taking. **Add courses** starts with repeats. Turn off **Repeat courses only** to search another section or include a tutorial. Press **Save courses** and check for clashes.
- Tap a class pencil to change a room, day, time or title, or remove a meeting. This keeps that person’s version of the entire course through refreshes. Choose **Courses → Restore from sheet** to resume automatic updates for that course. Personal entries and other people’s schedules remain separate.
- **Change section** asks before replacing imported courses and their edits. Manually added entries and sessions stay. **Manage** renames or removes local classmates.

Availability is an estimate based on classes and saved sessions. Confirm plans with the person. The app cannot see attendance, live location, grades or individual registration on the university system.

## Timetable source and refresh

<!-- begin sheet -->

[Open the configured Computing timetable](https://docs.google.com/spreadsheets/d/1vlTuotLw34fedME3gNQj09cZw-todVomxAiu5P1wZ6Q/edit)

<!-- end sheet -->

UniSync reads the public Google Sheet without changing it. The importer uses the BS programme and batch colour legend, weekday grids, merged slots and room notes. Verify electives, unusual entries and date-specific changes with the university. Repeat, tutorial and rescheduled listings are opt-in. Every saved meeting recurs weekly.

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

## Design

<!-- begin palette -->

| Colour | Hex | Use |
| --- | --- | --- |
| Beige | `#F5EBDB` | Page backgrounds and light paper surfaces |
| Brown | `#4B2E21` | Headings, selections, primary buttons and busy periods |
| Light brown | `#D3A576` | Free periods, time dividers and accents |

<!-- end palette -->

The interface uses lighter and darker tones of the same three colours. Selected controls use light text on a brown background. The timetable puts start and end times in a separate column and displays each free interval as a single item. Desktop layouts place the controls and the day’s schedule side by side.

Fraunces is used for headings and Manrope for body text. Both fonts and the two decorative WebP images ship with the app. The study desk and campus scenes are generated illustrations in a photographic style. The campus scene does not depict a verified location.

[Fraunces licence](assets/Fraunces-OFL.txt) · [Manrope licence](assets/OFL.txt) · [Icon source](assets/mark.svg)

<details>
<summary>More screens from the running app</summary>

<p align="center">
  <img width="24%" src="docs/screens/options.png" alt="Adjusting courses in an imported timetable">
  <img width="24%" src="docs/screens/review.png" alt="Reviewing two scanned classes before import">
  <img width="24%" src="docs/screens/sessions.png" alt="A recurring study session with a copyable invite">
  <img width="24%" src="docs/screens/campus.png" alt="Optional Campus account sign-in">
</p>

<p align="center">
  <img width="38%" src="docs/screens/study.png" alt="Deadlines with suggested study windows">
  <img width="38%" src="docs/screens/courses.png" alt="GPA, attendance and course targets">
</p>

![Side-by-side desktop timetable](docs/screens/wideTime.png)

</details>

## Configuration

| Setting | Where to set it | Purpose |
| --- | --- | --- |
| `UNISYNC_API` | Flutter build flag | Use `/api` for same-origin web hosting or a full HTTPS URL ending in `/api` for native builds. Leave unset for the local planner. |
| `UNISYNC_SHEET_ID` | Flutter build flag, Dart snapshot command and server environment | Use the same public sheet ID everywhere when the university moves to a new file. |
| `UNISYNC_DATABASE` | Server environment | Path to the SQLite database. Defaults to `campus.sqlite3` in the working directory. |
| `UNISYNC_TUTOR_MODEL` | Server environment | Optional installed Ollama model. Leave unset to hide the tutor. |

## API reference

Run the connected pilot, then open [the interactive API docs](http://127.0.0.1:8000/docs) for request schemas. Authenticated requests use the `Authorization` header with `Bearer <token>`. The API uses JSON except for raw screenshot uploads and plain-text timetable responses.

<!-- begin routes -->

| Request | Sign-in required | Purpose |
| --- | --- | --- |
| `POST /api/accept` | Yes | Redeem a friend code. |
| `POST /api/availability` | Yes | Replace the shared busy intervals or stop sharing with `null`. |
| `GET /api/friends` | Yes | List friends, shared schedules, share times and tutor availability. |
| `POST /api/invite` | Yes | Generate a single-use friend code valid for 15 minutes. |
| `POST /api/login` | No | Sign in with a handle and password. |
| `POST /api/logout` | Yes | Revoke the current session. |
| `GET /api/posts` | Yes | Read up to 100 posts and 50 replies per post. |
| `POST /api/posts` | Yes | Publish a campus notice. |
| `POST /api/posts/{post_id}/reply` | Yes | Reply to an existing notice. |
| `POST /api/register` | No | Create a pilot account and issue a session. |
| `POST /api/remove` | Yes | Remove a friend by handle. |
| `POST /api/scan` | No | Send the raw bytes of one PNG or JPEG and receive recognized text. |
| `GET /api/timetable/{tab}` | No | Read the index or a permitted daily tab from the configured sheet. |
| `POST /api/tutor` | Yes | Ask the configured study model a question. |
| `POST /api/{kind}/{item_id}/delete` | Yes | Delete your own post or reply. Use `posts` or `replies` as the kind. |

<!-- end routes -->

Busy intervals use Monday as day 0 and Sunday as day 6. Times are minutes after midnight in Pakistan time. For example, a Monday class from 8:30 to 9:50 AM is represented by the following snapshot.

```json
{"intervals": [{"day": 0, "start": 510, "end": 590}]}
```

Sending `{"intervals": null}` stops sharing. Updates replace the entire snapshot. To check the timetable connection, use `GET /api/timetable/index`. Only daily tab IDs discovered in that index are accepted.

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| No sections in a standalone build | Run `dart run tool/refresh_sheet.dart` before rebuilding. Confirm the generated file exists under `assets/schedules/`. |
| The saved timetable is still visible after a network error | Check the source and term, then retry with the refresh icon. A failed or incomplete refresh keeps the previous copy. |
| A course stopped updating | Check for an edited course in **Timetable → Courses**. Restore it from the sheet to discard that course’s personal changes. |
| A shared gap looks wrong | Check the day, selected classmates, minimum length, repeat courses, saved sessions and any overlapping entries. |
| Campus is missing | Build with `UNISYNC_API` and serve the connected app through FastAPI. Restart the app after changing build flags. |
| The scanner cannot read a timetable | Run `tesseract --list-langs` on the server and check for `eng`. Crop to a few text rows or use manual import. |

## Check the build

```sh
dart format --output=none --set-exit-if-changed lib test tool/refresh_sheet.dart
flutter analyze
flutter test --dart-define=UNISYNC_API=http://localhost:8000/api
python -m unittest discover -s server -v
python -m tool.update_readme --check
```

Use the server environment above for Python checks. The Flutter tests cover the sheet parser, personal edits, comparison, study planning, contrast, responsive layouts and a mock Campus connection. Server tests use temporary databases, real OCR and a simulated study model. Browser testing covers connected and offline builds. Native release testing on Android and iOS remains open.

### Package an offline copy

Build without the server flag and run the packaging script. Open the resulting `UniSync.html` in recent Chrome or Edge. It contains the snapshot available when you built it. Rebuild to distribute a newer timetable.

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
| [lib/palette.dart](lib/palette.dart) and [lib/campus.dart](lib/campus.dart) | Colour roles, surfaces and responsive cover imagery |
| [lib/editors.dart](lib/editors.dart) and [lib/study_editors.dart](lib/study_editors.dart) | Class, session, deadline and grade forms |
| [tool/refresh_sheet.dart](tool/refresh_sheet.dart) and [tool/pack_preview.py](tool/pack_preview.py) | Create the timetable snapshot and self-contained web file |
| [server](server) | FastAPI, SQLite, Tesseract and optional local model integration |
| [test](test) | Model and widget tests |

## Keeping the documentation current

1. Document changes to user flows, settings, storage and limitations with the implementation. Keep the [pilot plan](PRODUCT.md) aligned with the current release.
2. After a visual change, capture the affected screens from the running connected build and replace the corresponding files in [docs/screens](docs/screens). Use fictional student details. For the examples above, choose 2025 SE-A, add SE-B, then compare on Monday. Use the sample week for Study and Sessions.
3. Run `python -m tool.update_readme` from the project root with the server dependencies installed. It refreshes the version, SDK constraint, source link, colour table and API routes. Describe new routes in [tool/update_readme.py](tool/update_readme.py).
4. Run the checks above before committing. [Documentation tests](server/test_docs.py) catch stale generated sections and broken local links. Review the walkthroughs and screenshots manually.

See the [repository instructions](AGENTS.md) for future updates.
