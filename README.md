# UniSync

A Flutter prototype for students who need to find a recurring study time across different class sections. It runs without a server or an API key.

## Try the example

1. On **Find time**, select Monday and keep the 60-minute filter. The example group has two shared breaks, 11:30 AM to 1 PM and 3 to 4 PM.
2. Tap Ali to leave him out of the search. The first break now starts at 10:30 AM. Tap him again to include him.
3. Tap **Plan session**. The form starts with the minimum length you chose. Give it a name and a meeting place, then save it.
4. In **Sessions**, tap **Copy invite**. You can paste the invite into a group chat. The app never sends it automatically.
5. Return to **Find time**. The completed booking now blocks that hour for its participants.

## Use real timetables

Open the top-right **Demo week** menu and choose **Start fresh**. This clears all existing class and session entries and retains your display name. Choose **Manage** to edit your name or add a classmate. In **Timetable**, choose the person and weekday and tap **Add class**. A class can also represent a job, commute or any other recurring commitment. Use the pencil to change or delete an entry.

All entries repeat weekly in Pakistan time. The search covers 8 AM to 6 PM and assumes unrecorded time is free. Confirm schedules with your classmates before relying on a result. The example group and course details are fictional.

Data stays in local preferences. Anyone using the same browser profile or device may be able to view it. Use nicknames and avoid sensitive information. Clearing browser data or opening a local file from another location may reset your schedule. If storage is blocked, changes only last for that visit.

## Run the project

This build used Flutter 3.50.4 and Dart 3.14.4. Use the same SDK to reproduce the build. Unzip the project, enter the unisync folder and run the following commands.

```sh
flutter pub get
flutter run -d chrome
```

For Android, select a configured emulator or connected device using the ID from `flutter devices`. For iOS development, use a Mac with Xcode and configure signing for your device. The platform folders are included. Only the web build and Flutter tests were run for this prototype.

```sh
flutter analyze
flutter test
flutter build web --no-web-resources-cdn
```

To reproduce the optional offline HTML preview, run `python3 tool/pack_preview.py` after the web build. The script uses Python's standard library and the CanvasKit files from this Flutter build. Open the resulting file in a recent Chrome or Edge browser. A standard web deployment can serve the build/web directory directly.

## Find the code

| File | Role |
| --- | --- |
| lib/planner.dart | Weekly data model, time windows, collisions, invite formatting and JSON |
| lib/main.dart | App startup, local persistence, navigation and screen layouts |
| lib/widgets.dart | Group chart, day picker and visual theme |
| lib/campus.dart | Animated campus skyline drawn with Flutter CustomPainter |
| lib/editors.dart | Class, session and group forms |
| test/ | Planner checks and complete screen flows at four viewport widths |

The planner sorts the selected people's busy intervals and scans them once to find empty ranges. It accepts adjacent commitments, merges overlapping blocks and returns all gaps meeting the minimum duration. The longest matching break wins, with the earlier break winning ties. The scheduling algorithm runs in O(n log n) time for n selected commitments on a day.

The Manrope font license is included in assets/OFL.txt. See PRODUCT.md for the proposed pilot and future features.

## Import a week

Open **Timetable**, pick the person, and tap **Import classes**. Paste one class per line, review the week, and save the batch. Include the section in the course name and separate the room with a vertical bar.

```text
Mon 08:30-10:00 Data Structures (SE-A) | C-301
Wednesday 01:00 PM-02:30 PM Algebra | A-203
```

Use 24-hour or explicit AM/PM times throughout each range. Check every row before saving. The parser flags clashes, invalid ranges and missing days. Blank lines are ignored.

## Optional campus server

For a development build with screenshot recognition, install Python 3.12 and Tesseract with English language data. Run these commands from the repository root.

```sh
python3 -m venv .venv
. .venv/bin/activate
python -m pip install -r server/requirements.txt
python -m unittest discover -s server
flutter build web --no-web-resources-cdn --dart-define=UNISYNC_API=/api
python -m uvicorn server.app:app --host 127.0.0.1 --port 8000
```

Open http://127.0.0.1:8000. The scanner sends a selected PNG or JPEG to this server after confirmation. Crop to a list of rows. A dense timetable grid can require manual correction. Images are processed in memory with a 5 MB and 12 megapixel limit. On a phone build, supply the full HTTPS API address including `/api` instead. Without the build flag the app uses offline text entry only. Keep this development server private.

## Study

Track assignment deadlines and exams in Pakistan time. The planner suggests separate 45-minute blocks across the next seven days in order of urgency, excluding your classes and sessions. They are suggestions and do not repeat every week. Marking work complete releases its suggested time. An exam deadline is a point in time. Enter the actual exam hours as a commitment if they should block meetings.

Use **Study → Courses** to enter credit hours, grade points, and attendance targets. Blank grades are excluded from the credit-weighted GPA. The attendance estimate counts how many consecutive classes you need to attend to reach the target or how many absences still keep you at it. The sample values are fictional and all academic records stay local.
