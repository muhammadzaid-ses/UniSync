# UniSync | Product brief

## First pilot at FAST Islamabad

Start with one project group whose members attend different sections. The goal is to agree on a repeatable meeting time between classes. A successful test ends when the whole group accepts a slot without having to send their full timetables to a chat.

### A practical first trial

1. Ask three or four volunteers for the hours they want marked busy. Use nicknames and generic labels such as “Busy”.
2. Enter those hours on one device. Compare the proposed slots against their calendars.
3. Copy one invite and ask the group to confirm the time. Record how long setup took and how many messages were needed to agree.
4. Meet again a week later. Check whether the group still uses the plan and whether any timetable changes produced a false match.

Track setup time separately from time spent finding a slot. A fast search cannot compensate for a long setup process. If users routinely add classes incorrectly, improve entry before building more features.

## Proposed next releases

| Priority | Feature | Acceptance check |
| --- | --- | --- |
| 1 | Timetable screenshot import | Extract course, section, day, time and room. Flag uncertain fields and ask for approval before saving. Let students correct one row without rescanning. |
| 2 | Private group sync | Each member controls their own timetable and can share only busy intervals. Verify that another member cannot fetch course names, rooms or raw uploads. Allow leaving a group and revoking access. |
| 3 | Assignment deadlines | Add due dates and optional reminders, then show available study blocks before each deadline. |
| 4 | Attendance and GPA | Let users configure their own course thresholds, credit hours and grading scale. Explain each estimate and avoid implying access to official records. |

### AI and visual design

Use OCR to read timetable screenshots and a layout model to associate each text block with its weekday and time. A short animation could move recognized classes into the weekly grid. Provide an instant reduced-motion option. Prefer local processing and request consent before any upload. Keep the actual scheduling calculations deterministic and testable.

### Business hypothesis

Keep basic scheduling free for students. After a successful student pilot, ask society organizers whether they would pay for recurring event planning, attendance summaries or multiple committee calendars. Test interest with actual organizers before building paid features.
