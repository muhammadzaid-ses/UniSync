<p align="center">
  <img src="web/icons/Icon-192.png" width="68" alt="UniSync app icon">
</p>

# UniSync

**Compare timetables at FAST Islamabad, find a shared break and message your study group.** Sign in with your phone number, choose a nickname and open the same saved planner on another phone. UniSync is an independent student project.

<!-- begin build -->

**App version** `0.2.0+2` · **Dart SDK** `>=3.13.0 <4.0.0`

<!-- end build -->

<!-- begin pilot -->

[Open UniSync](https://unisync-production-c5b564a6.up.railway.app/) · [SMS configuration](https://unisync-production-c5b564a6.up.railway.app/api/auth/status)

<!-- end pilot -->

[Phone sign-in](#phone-sign-in) · [Chats](#chats-and-groups) · [Timetables](#compare-two-timetables) · [Deployment](#deploy-the-server) · [API](#api-reference) · [Tests](#check-the-build)

<p align="center">
  <img width="24%" src="docs/screens/login.png" alt="Phone sign-in">
  <img width="24%" src="docs/screens/finder.png" alt="Shared break across two sections">
  <img width="24%" src="docs/screens/timetable.png" alt="Room numbers and class times">
  <img width="24%" src="docs/screens/room.png" alt="A study group arranging a library meeting">
</p>

**Pilot status.** The web app and native builds share the Railway server. The server uses a persistent volume mounted at `/data` and can sleep when idle. Opening the app may take a moment after a quiet period. SMS configuration returns `{"configured":false}` while provider settings are missing. UniSync checks this before transmitting a phone number. A true result checks configuration only. It cannot confirm carrier delivery. The screenshots show the running web client with fictional accounts and a simulated SMS provider. The test suite sends no real texts. Live carrier delivery and signed native builds on physical phones still need testing.

## Phone sign-in

1. Enter a Pakistani mobile number starting with `03` or `+923`, or an international number with its country code and a leading `+`. Tap **Send code**.
2. Enter the code from the SMS. UniSync allows five checks per challenge, a 45-second resend interval and a ten-minute verification window. A resend replaces the previous challenge.
3. On first sign-in, choose a unique nickname of 3–24 English letters, digits or underscores. The name keeps the capitalization you chose. For instance, choosing `Hira_SE` reserves `hira_se` too. The setup ticket lasts ten minutes.
4. On subsequent sign-ins, verifying that same number opens its saved account. Open the profile menu or **Campus** to sign out.

<p align="center">
  <img width="30%" src="docs/screens/verify.png" alt="SMS code entry and resend timer">
  <img width="30%" src="docs/screens/profile.png" alt="First-time nickname selection">
  <img width="30%" src="docs/screens/start.png" alt="The first week of a new account">
</p>

### What stays after sign-out?

| Data | What happens |
| --- | --- |
| Sign-in session | Held in memory for up to 12 hours. Restarting the app or reloading the browser requires a new SMS. Sign-out clears this device and requests revocation of this session. Other signed-in devices retain their own sessions. |
| Planner and study data | The server saves sections, personal edits, classmate labels, sessions, deadlines, grades and attendance per account. A different number opens a separate account. |
| Friends, shared hours and messages | Kept on the server. Signing out leaves them intact. Stop sharing separately to withdraw your availability. |
| Public timetable | The app may cache the public FAST sheet on the device. The online planner never saves its private snapshot to device preferences. |
| Previous offline release | Older guest planners have no verified owner and stay in the old device storage. The new app ignores them. Password-only accounts have no automatic migration and their handles remain reserved. Keep your old copy until you have re-entered any information you need. |

Edits save in order. While signed in, UniSync checks for external edits every 20 seconds and on resume. If another device saves first, the server rejects stale writes. **Reload** opens the latest saved week and discards any unsynced changes after confirmation. A connection error leaves pending edits in memory. Retry before closing the app. The **Start fresh** and **Load sample week** actions replace the account planner on all devices after confirmation.

## Chats and groups

1. In **Campus → Friends**, choose **Invite** and share the one-use friend code privately. Your friend enters it under **Use code**. It expires after 15 minutes. Creating another code invalidates the previous one. Keep SMS sign-in codes to yourself.
2. Open **Chats → New chat** and choose a connected friend. Both people see the other person’s own nickname. Reopening a direct chat returns its history.
3. Under **New group**, give the study group a title and select up to 24 friends by their registered nicknames. Each invitee can join or decline. Pending invitees can see the group title, inviter and current members. Only joined members can read the history or send messages.
4. The server takes each sender’s nickname from their verified session. A group creator cannot rename members. Swipe across the member list at the top of a large group to see more nicknames. Leaving a group removes access. Prior messages remain for the other members. Removing a friend disables direct chat and cancels pending invitations between the two accounts. Existing shared groups remain separate.

<p align="center">
  <img width="30%" src="docs/screens/chats.png" alt="Chats inbox with the latest message">
  <img width="30%" src="docs/screens/group.png" alt="Group invitation with an exact profile nickname">
  <img width="30%" src="docs/screens/room.png" alt="Messages from two members with timestamps in Pakistan time">
</p>

Open conversations check for new text every three seconds and the inbox checks every six seconds. Messages support up to 2,000 characters. Tap **Earlier messages** to fetch another page. There are no background push notifications or file attachments.

### Sharing availability

A section comparison can use a private label for a classmate. It never creates a friend or group membership. A friend can choose **Share busy hours** in Campus to share only their weekday and start and end times. **Update hours** replaces that snapshot after a schedule change. **Stop sharing** withdraws it. Sharing applies to all connected friends, including new ones. Class names, rooms, grades and deadlines stay out of this snapshot.

The **Board** supports Market, Lost & found, Events and Communities posts, replies and author deletion. These posts are visible to signed-in accounts. The optional **Tutor** sends questions to a model on the server.

## Compare two timetables

1. Open **Find time → Choose section**. Pick your batch, programme and section. If your batch has split labs, pick your lab section. Its shared lectures are included.
2. Tap **Add classmate** and select their section. A label is optional and stays in your account. Adding someone here sends no invitation or notification.
3. Tap a weekday to see classes, rooms and gaps from 8 AM to 6 PM in Pakistan time. Choose **Compare with me** for the times you both have free. **Find time** lets you select more classmates or change the minimum break.
4. Choose **Plan session** to reserve a weekly slot in your account. **Sessions → Copy invite** copies its details if you want to share them.

For example, the Fall 2026 sheet gives **2025 SE-A** a Monday Data St class in **C-603** from **8:30 to 9:50 AM**. Comparing SE-A with SE-B gives a shared break from **3:50 to 6 PM**. In the chart, dark brown blocks are busy periods and light brown blocks show shared breaks. The dots under each day indicate up to three matching breaks.

![Desktop comparison for two sections](docs/screens/wide.png)

### Adjust a personal schedule

- In **Timetable**, select a person and open **Courses**. Clear the courses they aren't taking. **Add courses** starts with repeats. Turn off **Repeat courses only** to search another section or include a tutorial. Press **Save courses** and check for clashes.
- Tap a class pencil to change a room, day, time or title, or remove a meeting. This keeps that person’s version of the entire course through refreshes. Choose **Courses → Restore from sheet** to resume automatic updates for that course. Personal entries and other people’s schedules remain separate.
- **Change section** asks before replacing imported courses and their edits. Manually added entries and sessions stay. **Manage** renames or removes your private planner entries for classmates.

Availability is an estimate based on classes and saved sessions. Confirm plans with the person. The app cannot see attendance, live location, grades or individual registration on the university system.

## Timetable source and refresh

<!-- begin sheet -->

[Open the configured Computing timetable](https://docs.google.com/spreadsheets/d/1vlTuotLw34fedME3gNQj09cZw-todVomxAiu5P1wZ6Q/edit)

<!-- end sheet -->

UniSync reads the public Google Sheet without changing it. The importer uses the BS programme and batch colour legend, weekday grids, merged slots and room notes. Verify electives, unusual entries and date-specific changes with the university. Repeat, tutorial and rescheduled listings are opt-in. Every saved meeting recurs weekly.

Native Flutter builds read the public sheet directly. Connected web builds read it through a same-origin relay that caches the index and day tabs for up to 15 minutes. Both refresh at launch, every 30 minutes while open and on resume if at least 15 minutes have passed. Use the refresh icon in **Timetable** to check sooner. Failed downloads keep the previous timetable. Check the displayed term and review any missing section or course before relying on the schedule.

If the university publishes a new file in the same layout, pass its Google Sheets ID with `--dart-define=UNISYNC_SHEET_ID=...` to Flutter, set `UNISYNC_SHEET_ID` on the web server to the same value, and regenerate any bundled sheet snapshot with `dart run -DUNISYNC_SHEET_ID=... tool/refresh_sheet.dart`. Choose your section again to approve a change of source or term.

<p align="center">
  <img width="30%" src="docs/screens/sections.png" alt="Choosing a FAST section">
  <img width="30%" src="docs/screens/timetable.png" alt="A classmate’s Monday timetable">
  <img width="30%" src="docs/screens/finder.png" alt="A shared break on Monday">
</p>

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
  <img width="24%" src="docs/screens/campus.png" alt="Connected friend with private availability">
</p>

<p align="center">
  <img width="38%" src="docs/screens/study.png" alt="Deadlines with suggested study windows">
  <img width="38%" src="docs/screens/courses.png" alt="GPA, attendance and course targets">
</p>

![Side-by-side desktop timetable](docs/screens/wideTime.png)

</details>

## Deploy the server

Use one Linux x86-64 container with a persistent volume, an HTTPS domain and outbound access to Twilio Verify and the public Google Sheet. Keep SQLite on a single server. A static file host alone cannot run this version.

### Configuration

| Setting | Where to set it | Purpose |
| --- | --- | --- |
| `TWILIO_ACCOUNT_SID` | Server secret | Twilio account identifier beginning with AC |
| `TWILIO_AUTH_TOKEN` | Server secret | API credential for that account |
| `TWILIO_VERIFY_SERVICE_SID` | Server secret | Verify service identifier beginning with VA |
| `UNISYNC_PHONE_KEY` | Server secret | Stable random key of at least 32 characters used to match phone numbers to accounts |
| `UNISYNC_DATABASE` | Server environment | Persistent SQLite file. The image uses `/data/unisync.sqlite3`. Local Python defaults to `campus.sqlite3`. |
| `PORT` | Container environment | HTTP listener behind the host’s HTTPS proxy. Defaults to 8000. |
| `UNISYNC_API` | Flutter build flag | Web uses `/api` on the same origin. Native builds default to the UniSync pilot. Override with a full HTTPS address ending in `/api` when self-hosting. |
| `UNISYNC_SHEET_ID` | Flutter build flag or Docker build argument, and server environment | Use the same public sheet ID on both sides when FAST changes files. |
| `UNISYNC_TUTOR_MODEL` | Server environment | Optional local Ollama model. Leave unset to hide Tutor. |

1. Create a [Twilio Verify service](https://www.twilio.com/docs/verify/api/service) with SMS enabled for the intended destinations. Check sender requirements, spending limits and destination permissions before using real numbers. SMS attempts may incur charges.
2. Generate the phone key once with `python -c "import secrets; print(secrets.token_hex(32))"`. Save it in a private secret manager. Back it up separately from the database. Replacing it breaks the lookup for existing accounts. Supply all four secrets through the hosting environment. Keep them out of Flutter, screenshots, Git and logs.
3. On a Docker host such as Railway, connect the repository root, build the [Dockerfile](Dockerfile), attach a persistent volume at `/data`, configure the four secrets, then expose the service over HTTPS. Run one replica. Use `/healthz` to check that the process started. It does not send a text or test credentials.
4. Open the HTTPS domain on two phones. With consenting test numbers, check SMS delivery, exchange a friend code, invite and join a group, send a message, then sign out and sign back in. Restart the container and check persistence before inviting students.

For a local Docker smoke test, export the four secrets in the shell first. The following command forwards them by name.

```sh
docker build -t unisync .
docker run --rm -p 127.0.0.1:8000:8000 -v unisync-data:/data \
  -e TWILIO_ACCOUNT_SID -e TWILIO_AUTH_TOKEN -e TWILIO_VERIFY_SERVICE_SID \
  -e UNISYNC_PHONE_KEY unisync
```

### Run from source

Use Flutter 3.50.4, Python 3.12, SQLite 3.35 or newer, and Tesseract with English language data for image imports. Run these commands from the repository root.

```sh
python -m venv .venv
. .venv/bin/activate
python -m pip install -r server/requirements.txt
flutter pub get
flutter build web --release --no-web-resources-cdn --dart-define=UNISYNC_API=/api
python -m uvicorn server.app:app --host 127.0.0.1 --port 8000
```

Open [localhost](http://127.0.0.1:8000/) in a browser. The login screen loads without credentials. SMS requests fail closed until all secrets are configured. The server serves the web build if present at startup. Use `dart run tool/refresh_sheet.dart` before the build to include an optional snapshot of the public sheet. Git and Docker exclude downloaded timetable JSON.

For a connected archive, run `python tool/pack_preview.py` after building. Extract `build/UniSync-server.zip` on the target host, install its server requirements, configure secrets and start Uvicorn from the extracted root. The standalone offline HTML preview belongs to the previous release.

For the UniSync pilot, connect your phone to a development machine and run `flutter run`. For your own deployment, substitute your server URL in the following command.

```sh
flutter run --dart-define=UNISYNC_API=https://your-host.example/api
```

### Privacy and operational limits

- The provider receives the number and code to complete SMS verification. UniSync stores a keyed phone identifier, hashed challenges and session tokens, and the provider verification identifier. It does not store the raw phone number or SMS code in the identity tables. A verified number establishes access to a phone number only. University membership is unverified.
- The server limits sends to eight per number per rolling day, eight per client IP per minute and 100 across the service per hour. Failed sends can count toward those limits. Configure the reverse proxy to report trusted client addresses. Keep request bodies and authorization headers out of logs.
- Operators with database access can read planner data and chat text. Messages have no end-to-end encryption. Protect the host and backups and test recovery. A user who loses access to a number has no self-service recovery flow. Review number reassignment, retention, deletion and moderation before wider rollout.
- Screenshot recognition sends the chosen PNG or JPEG to the server after confirmation. Crop personal information first. The image limit is 5 MiB and 12 megapixels. Tesseract reads it in memory. Review the rows before saving.

## API reference

All routes below use JSON except the raw image upload and the timetable response. Use `Authorization: Bearer <token>` on protected requests. The public status endpoint returns only a configuration flag. The three authentication POST endpoints require a number, a challenge with a code, or a single-use setup ticket respectively. The interactive schema is available at `/docs` on the running server.

<!-- begin routes -->

| Request | Sign-in required | Purpose |
| --- | --- | --- |
| `POST /api/accept` | Yes | Redeem a friend code. |
| `POST /api/auth/profile` | No | Redeem a setup ticket to claim a unique nickname once. |
| `POST /api/auth/send` | No | Request an SMS and receive a temporary challenge. |
| `GET /api/auth/status` | No | Check whether the server has SMS settings without sharing a number or sending a code. |
| `POST /api/auth/verify` | No | Exchange a challenge and valid code for a session or setup ticket. |
| `POST /api/availability` | Yes | Replace the shared busy intervals or stop sharing with `null`. |
| `GET /api/chats` | Yes | List your conversations and pending group invitations. |
| `POST /api/chats` | Yes | Start a direct chat or invite verified friends to a group. |
| `POST /api/chats/{chat}/membership` | Yes | Accept or decline an invitation, or leave a group. |
| `GET /api/chats/{chat}/messages` | Yes | Read up to 50 messages. Page with `before` or `after`. |
| `POST /api/chats/{chat}/messages` | Yes | Send text with a retry identifier. The session supplies the sender. |
| `GET /api/friends` | Yes | List friends, shared schedules, share times and tutor availability. |
| `POST /api/invite` | Yes | Generate a single-use friend code valid for 15 minutes. |
| `POST /api/logout` | Yes | Revoke the current session. |
| `GET /api/planner` | Yes | Read your saved planner. Send `since` to skip an unchanged snapshot. |
| `POST /api/planner` | Yes | Save a private snapshot with its expected revision. |
| `GET /api/posts` | Yes | Read up to 100 posts and 50 replies per post. |
| `POST /api/posts` | Yes | Publish a campus notice. |
| `POST /api/posts/{post_id}/reply` | Yes | Reply to an existing notice. |
| `POST /api/remove` | Yes | Remove a friend by handle. |
| `POST /api/scan` | Yes | Send the raw bytes of one PNG or JPEG and receive recognized text. |
| `GET /api/timetable/{tab}` | Yes | Read the index or a permitted daily tab from the configured sheet. |
| `POST /api/tutor` | Yes | Ask the configured study model a question. |
| `POST /api/{kind}/{item_id}/delete` | Yes | Delete your own post or reply. Use `posts` or `replies` as the kind. |

<!-- end routes -->

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| SMS unavailable | Verify the four server settings, the provider’s SMS delivery records and allowed destinations. Never paste an OTP or an auth token into a bug report. |
| Code expired or too many requests | Wait for the countdown and request a fresh code. Repeated attempts can reach provider or local limits. |
| Empty account | Check the phone number, API URL, database mount and phone key. Older device-only planners stay separate. |
| Friend missing from New group | Both people must have completed phone sign-in and accepted a Campus friend code. A section label is private. |
| Wrong room or term | Check the linked source and refresh. Confirm personal course overrides before restoring a course from the sheet. |
| Scan unavailable | Install the English Tesseract package, crop the image or paste text. |

## Check the build

```sh
dart format --output=none --set-exit-if-changed lib test tool/refresh_sheet.dart
flutter analyze
flutter test --dart-define=UNISYNC_API=http://localhost:8000/api
python -m unittest discover -s server -v
python -m tool.update_readme --check
```

Tests run with temporary databases and simulated provider responses. They cover SMS checks, expired sessions, nickname ownership, account isolation, chat permissions, invitations, history, parallel planner edits, imports, availability, study tools and responsive layouts. The OCR tests use Tesseract. Run the two-phone deployment check separately for live delivery.

## Code map

| Path | Responsibility |
| --- | --- |
| [lib/phone_login.dart](lib/phone_login.dart) and [server/identity.py](server/identity.py) | Phone verification, nickname setup and account storage |
| [lib/account.dart](lib/account.dart) | Save queue, retry and revision conflict detection |
| [lib/chats.dart](lib/chats.dart) and [server/chats.py](server/chats.py) | Friend selection, invitations, conversations and access checks |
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
| [tool/refresh_sheet.dart](tool/refresh_sheet.dart) and [tool/pack_preview.py](tool/pack_preview.py) | Create the optional public sheet snapshot and connected server archive |
| [server](server) | FastAPI, SQLite, Tesseract and optional local model integration |
| [test](test) | Model and widget tests |

## Keeping the documentation current

1. Document changes to user flows, settings, storage and limitations with the implementation. Keep the [pilot plan](PRODUCT.md) aligned with the current release.
2. After a visual change, capture the affected screens from the running connected build and replace the corresponding files in [docs/screens](docs/screens). Use fictional student details. For the examples above, choose 2025 SE-A, add SE-B, then compare on Monday. Use the sample week for Study and Sessions.
3. Run `python -m tool.update_readme` from the project root with the server dependencies installed. It refreshes the version, SDK constraint, pilot and sheet links, colour table and API routes. Describe new routes in [tool/update_readme.py](tool/update_readme.py).
4. Run the checks above before committing. [Documentation tests](server/test_docs.py) catch stale generated sections and broken local links. Review the walkthroughs and screenshots manually.

See the [repository instructions](AGENTS.md) for future updates.
