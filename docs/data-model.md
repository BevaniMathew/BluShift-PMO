# Project Planner — Data Model v1

## 1. Storage conventions

- Firestore document IDs are generated strings.
- All timestamps are stored as UTC Firestore timestamps.
- Calendar dates are stored as normalized date values with no time-of-day meaning.
- Dates are interpreted using the project's timezone.
- Deletion is soft unless performed by an administrative recovery process.
- `schedule_version` is incremented on every committed plan mutation.

## 2. Firestore hierarchy

```text
users/{userId}
people/{personId}
projects/{projectId}
projects/{projectId}/phases/{phaseId}
projects/{projectId}/tasks/{taskId}
projects/{projectId}/tasks/{taskId}/allocations/{allocationId}
projects/{projectId}/scheduleChanges/{changeId}
projects/{projectId}/scheduleChanges/{changeId}/items/{itemId}
```

## 3. User

| Field | Type | Notes |
|---|---|---|
| id | string | Firebase Authentication UID |
| display_name | string | |
| email | string | Approved account |
| created_at | timestamp | |
| last_seen_at | timestamp | |

Authentication is required for data protection even though v1 has no permission-management UI.

## 4. Person

| Field | Type | Notes |
|---|---|---|
| id | string | Stable internal identifier |
| name | string | |
| default_daily_capacity_hours | number | Defaults to 8 |
| resource_planner_id | string, nullable | Future integration mapping |
| active | boolean | |
| created_at | timestamp | |
| updated_at | timestamp | |

## 5. Project

| Field | Type | Notes |
|---|---|---|
| id | string | |
| name | string | |
| description | string, nullable | May hold client context |
| timezone | string | Defaults to Africa/Johannesburg |
| calendar_type | enum | `Weekdays` in v1 |
| project_start_date | date | |
| target_end_date | date, nullable | Desired completion |
| baseline_end_date | date, nullable | Set when plan is fixed |
| planned_end_date | date, nullable | Current committed end |
| status | enum | Planning / Active / Complete |
| schedule_version | integer | Optimistic concurrency control |
| unresolved_change_count | integer | Derived/cached |
| created_at | timestamp | |
| updated_at | timestamp | |
| completed_at | timestamp, nullable | |
| completion_note | string, nullable | |
| deleted_at | timestamp, nullable | Soft deletion |

## 6. Phase

Phases are visual and organizational containers. They are not independently scheduled.

| Field | Type | Notes |
|---|---|---|
| id | string | |
| project_id | string | |
| name | string | |
| sort_order | number | |
| created_at | timestamp | |
| updated_at | timestamp | |
| deleted_at | timestamp, nullable | |

Phase start, end, progress, and allocation are derived from its non-deleted descendant tasks.

## 7. Task

| Field | Type | Notes |
|---|---|---|
| id | string | |
| project_id | string | |
| phase_id | string | Required |
| parent_task_id | string, nullable | Null for top-level task |
| sort_order | number | Order within parent/phase |
| name | string | |
| owner_person_id | string, nullable | Accountability only |
| duration_days | integer | Ignored when task has subtasks; zero for milestone |
| dependency_task_ids | array<string> | Finish-to-start only |
| manual_start_date | date, nullable | Used when dependency array is empty |
| baseline_start_date | date, nullable | Immutable after Fix Plan |
| baseline_end_date | date, nullable | Immutable after Fix Plan |
| planned_start_date | date, nullable | Current committed plan |
| planned_end_date | date, nullable | Current committed plan |
| actual_end_date | date, nullable | Completion date |
| execution_status | enum | Not Started / In Progress / Done |
| health | enum | On Track / At Risk / Blocked |
| percent_complete | integer | 0–100 |
| is_milestone | boolean | |
| created_at | timestamp | |
| updated_at | timestamp | |
| deleted_at | timestamp, nullable | |

Rules:

- A subtask cannot have children.
- A milestone has zero duration and the same start/end date.
- A parent task's schedule and progress roll up from its subtasks.
- Dependencies may point to a leaf task or a parent task.
- Depending on a parent means waiting for all its subtasks to finish.
- Setting Actual end sets execution status to Done and percent complete to 100.

## 8. Task Allocation

| Field | Type | Notes |
|---|---|---|
| id | string | |
| project_id | string | Denormalized for export |
| task_id | string | |
| person_id | string | |
| role | string, nullable | |
| hours_per_day | number | Greater than 0 |
| start_date | date | Defaults to task planned start |
| end_date | date | Defaults to task planned end |
| inherits_task_dates | boolean | True until PM manually overrides range |
| created_at | timestamp | |
| updated_at | timestamp | |
| deleted_at | timestamp, nullable | |

Derived daily demand exists for each working day from allocation start through allocation end, inclusive.

`total_effort_hours = working_day_count × hours_per_day`

Multiple allocations may exist for the same task and person only when their date ranges do not overlap.

## 9. Schedule Change

| Field | Type | Notes |
|---|---|---|
| id | string | |
| project_id | string | |
| trigger_task_id | string | |
| trigger_type | enum | Actual Completion / Plan Revision |
| detected_at | timestamp | |
| detected_schedule_version | integer | Version used for proposal |
| variance_working_days | integer | Positive late, negative early |
| decision | enum | Pending / Confirmed / Rejected |
| decided_at | timestamp, nullable | |
| decision_note | string, nullable | |
| old_project_end_date | date | |
| proposed_project_end_date | date | |
| applied_project_end_date | date | |
| introduced_capacity_warning_count | integer | |

## 10. Schedule Change Item

| Field | Type | Notes |
|---|---|---|
| id | string | |
| schedule_change_id | string | |
| task_id | string | |
| old_start_date | date | |
| proposed_start_date | date | |
| applied_start_date | date | |
| old_end_date | date | |
| proposed_end_date | date | |
| applied_end_date | date | |
| allocation_ids_moved | array<string> | |

Applied dates equal old dates for rejected changes.

## 11. Derived views

### Phase rollup

- Start: earliest descendant planned start.
- End: latest descendant planned end.
- Progress: duration-weighted progress of leaf tasks.

### Project rollup

- Planned end: latest non-deleted task planned end.
- Progress: duration-weighted progress of non-milestone leaf tasks.

### Daily allocation

For each active allocation:

1. Enumerate working dates from start through end.
2. Produce the allocation's hours on every date.
3. Sum by person and date.
4. Compare with the person's daily capacity.

## 12. Atomic-write boundaries

Confirming or rejecting a schedule proposal writes atomically:

- Trigger task actual completion and 100% progress
- Updated task planned dates when confirmed
- Updated inherited allocation dates when confirmed
- Updated project planned end
- Project schedule version increment
- Schedule Change
- Schedule Change Items

The write fails if the stored project schedule version differs from the proposal's detected version.

## 13. Security direction

- Firebase Authentication is mandatory.
- Firestore rules allow the approved UID to read and write v1 data.
- No collection is publicly readable or writable.
- App Check is enabled for production.
- Administrative backup data is not exposed to the client.

