# UniSync contributor notes

Keep README.md current with each feature, design, configuration and build change. Update the affected walkthroughs and limitations in the same commit. For visible changes, run the app, check phone and desktop layouts, and replace the relevant images in docs/screens with captures of the running build. Use public section data and fictional student details.

Run `python -m tool.update_readme` after changing the Flutter manifest, sheet source, palette or API. Document any new endpoint in `tool/update_readme.py`. Verify the result with `python -m tool.update_readme --check` and the tests listed in README.md.

Keep downloaded timetable data, local accounts, database files and standalone builds out of Git. Preserve local schedule overrides and the separation between section comparison and opt-in Campus sharing.
