# BluShift PMO

BluShift's internal delivery PMO — plan client engagements, run them on a Kanban
board, track margin, and see the whole portfolio at a glance.

Built with Flutter Web. See the full [Product Specification v2](docs/product-spec-v2.md).

## What it does

- **Portfolio dashboard** — health, average progress and sale-vs-cost margin across
  every engagement, with charts and clickable "needs attention" drill-downs.
- **Guided project setup** — a full-page wizard for staged (gated) or sprint-based
  delivery, including enhancement buckets linked to a parent project.
- **Timeline** — dependency-driven Gantt with an immutable baseline and
  schedule-impact resolution (shift or hold) when work finishes off-plan.
- **Delivery Kanban** — tasks as cards in To do / In progress / Blocked / Done,
  filterable by phase and person, with per-card feedback.
- **People, roles & rates** — PM / Admin / Developer roles with hourly cost and
  sale rates that drive cost and margin.
- **Commercials** — sale price vs derived cost = margin, baselined at Fix Plan,
  with a cost burn-down and margin trend.
- **Two personas** — a manager shell (Dashboard / Projects / People) and a
  developer "My work" shell, switchable via a "view as" control.
- **Change Log** — a populated activity feed of completions, blockers,
  assignments and schedule decisions.

Assignment drives the data flow: assigning a person to a task creates their
allocation, which flows to the Allocation board (hours) and Commercials (cost).

## Run locally

The `preview.dart` entry point runs the app on seeded in-memory data with no
sign-in — best for local exploration:

```sh
flutter pub get
flutter run -t lib/preview.dart -d chrome
```

The default `main.dart` entry runs the Firebase-backed build behind Google
sign-in (a `.claude/launch.json` is included for the web-server dev target).

## Verify

```sh
flutter analyze
flutter test

cd packages/scheduling_engine
dart test
```

## Structure

```text
lib/
├── core/
│   ├── shell/          # AppSidebar, WorkspaceRoot (role routing + view-as)
│   ├── theme/          # BluShift design system
│   ├── firebase/       # Firestore repositories
│   └── format.dart
├── features/
│   ├── dashboard/      # portfolio dashboard + charts
│   ├── people/         # People registry, roles, rates
│   ├── commercials/    # margin calculator + Commercials view
│   ├── developer/      # developer "My work" shell + card
│   ├── projects/       # portfolio, setup wizard, overview
│   ├── timeline/       # Gantt, Kanban, allocation, task/assignee/activity, change log
│   └── framework/      # 6-stage delivery framework
├── main.dart           # Firebase entry (auth)
└── preview.dart        # in-memory entry (no auth)

packages/
└── scheduling_engine/  # pure-Dart working-day calendar + calculator

docs/
├── product-spec-v2.md  # current spec
├── product-spec-v1.md  # original (superseded)
├── data-model.md
├── user-flows.md
├── scheduling-rules.md
└── acceptance-criteria.md
```

## Roles & data

The seeded portfolio has one project per engagement type across a small team
(Bevani — PM, Thandi — Admin, Ezile / Daniel / Sheldon — Developers). Use the
sidebar footer switcher to view the app as any of them. Data is held in memory
for the preview build; the Firebase build persists to Cloud Firestore.
