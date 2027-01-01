# UniSync contributor notes

Keep README.md current with each feature, design, configuration and build change. Update the affected walkthroughs and limitations in the same commit. For visible changes, run the app, check phone and desktop layouts, and replace the relevant images in docs/screens with captures of the running build. Use public section data and fictional student details.

Run `python -m tool.update_readme` after changing the Flutter manifest, sheet source, palette or API. Document any new endpoint in `tool/update_readme.py`. Verify the result with `python -m tool.update_readme --check` and the tests listed in README.md.

Keep downloaded timetable data, credentials, phone numbers, database files and compiled builds out of Git. Preserve personal schedule overrides. Private section labels belong only to the account planner. Use authenticated profile nicknames for all chats and membership checks.

Verify phone sign-in, account isolation and sign-out when changing authentication or persistence. Mock SMS delivery only in isolated tests. Keep the production server free of fixed codes and test login paths. Document new service configuration and any data migration in README.md.
