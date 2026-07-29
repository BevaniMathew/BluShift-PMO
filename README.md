# Project Planner

BluShift's internal project scheduling and allocation tool.

## Current implementation

The first Flutter vertical slice includes:

- Projects list with status filters
- Seeded planning and active projects
- Create Project dialog
- Navigation into an empty project Timeline
- Repository abstraction ready for a Firestore implementation
- A standalone pure Dart scheduling-engine package
- Initial working-day calendar tests

Firebase is intentionally not configured yet. The current repository stores data
in memory so the application can run before project credentials and environments
are established.

## Run locally

```sh
flutter pub get
flutter run -d chrome
```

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
├── features/
│   ├── projects/
│   └── timeline/
└── main.dart

packages/
└── scheduling_engine/

docs/
├── product-spec-v1.md
├── user-flows.md
├── data-model.md
├── scheduling-rules.md
└── acceptance-criteria.md
```

## Next vertical slice

Implement phase creation, task creation, and the first interactive timeline rows.
