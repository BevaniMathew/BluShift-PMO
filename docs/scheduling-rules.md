# Project Planner — Scheduling Rules v1

## 1. Calendar

- V1 schedules use working days.
- Monday through Friday are working days.
- Saturday and Sunday are skipped.
- South African public holidays are not excluded in v1.
- The calendar design must permit configurable holidays later.
- Project dates use the project's timezone.

## 2. Inclusive duration convention

A one-day task starts and ends on the same working day.

```text
planned_end = add_working_days(planned_start, duration_days - 1)
```

Examples:

| Start | Duration | End |
|---|---:|---|
| Mon 7 Sep | 1 | Mon 7 Sep |
| Mon 7 Sep | 2 | Tue 8 Sep |
| Fri 11 Sep | 2 | Mon 14 Sep |

## 3. Manual-start tasks

A task with no dependencies starts on `manual_start_date`.

It is invalid if both conditions are true:

- Dependency list is empty.
- Manual start is empty.

## 4. Dependent tasks

V1 supports finish-to-start dependencies only.

A dependent task starts on the first working day after the latest planned end among all dependencies.

```text
planned_start =
  next_working_day(max(dependency planned ends))
```

Multiple dependencies act as an AND condition.

## 5. Milestones

- Duration is zero.
- Planned start and planned end are the same working date.
- A milestone dependent on another task occurs on the next working day after that task finishes.
- Milestones do not contribute to weighted progress.

## 6. Parent-task rollup

A task with subtasks does not use its own duration.

- Planned start: earliest subtask planned start.
- Planned end: latest subtask planned end.
- Baseline start/end: equivalent rollup from baseline subtask dates.
- Progress: duration-weighted progress of non-milestone subtasks.

A dependency on a parent waits until the latest-ending subtask finishes.

## 7. Phase rollup

Phases are containers and are not nodes in the dependency graph.

- Phase start: earliest descendant task start.
- Phase end: latest descendant task end.
- Phase progress: duration-weighted progress of leaf tasks.

Tasks cannot depend directly on phases.

## 8. Graph validation

The scheduler rejects:

- A task depending on itself.
- Direct or indirect dependency cycles.
- A parent depending on its own subtask.
- A subtask depending on its parent.
- A task depending on a deleted or missing task.
- A subtask with children.

Cycle validation runs before every schedule calculation.

## 9. Planning recalculation

While project status is Planning, recalculation runs after changes to:

- Manual start
- Duration
- Dependency
- Parent relationship
- Milestone setting
- Task deletion/restoration

The calculated draft replaces the prior draft without a confirmation dialog because no fixed baseline exists.

## 10. Baseline creation

Fix Plan:

1. Validates the graph and all start sources.
2. Calculates the complete draft.
3. Copies task calculated dates into baseline dates.
4. Copies the same dates into current planned dates.
5. Stores baseline and current project end.
6. Changes project to Active.

Baseline dates never change.

## 11. Active plan changes

Changing an Active task's duration, dependency, manual start, hierarchy, or milestone setting uses Revise Plan:

1. Apply edits to a temporary graph.
2. Calculate a proposed schedule.
3. Compare it with current planned dates.
4. Preview affected tasks, project end, and allocations.
5. Commit only after PM confirmation.

## 12. Actual completion

When Actual end is entered:

- Execution status becomes Done.
- Percent complete becomes 100.
- Actual end is preserved whether the schedule proposal is confirmed or rejected.

If Actual end equals Current planned end, no downstream proposal is required.

If it differs, calculate a proposed schedule.

## 13. Downstream recalculation

The scheduler must not shift every descendant by the trigger variance blindly.

It must:

1. Apply the trigger's Actual end as the effective dependency end in a temporary schedule.
2. Traverse downstream tasks in topological order.
3. Recalculate each earliest valid start.
4. Preserve later constraints produced by other dependencies.
5. Recalculate parent rollups.
6. Include only tasks whose proposed dates differ from current planned dates.
7. Recalculate project end.

Example:

```text
Development ─┐
             ├─ UAT
Content ─────┘
```

If Development finishes three days late but Content still ends later, UAT does not move.

## 14. Late completion

For Actual end later than Current planned end:

- Variance is positive.
- Dependent tasks may move later.
- Inherited allocations move with confirmed task movement.
- Project end may move later.

The PM chooses Confirm or Reject.

## 15. Early completion

For Actual end earlier than Current planned end:

- Variance is negative.
- Remaining planned allocation for the completed task after Actual end is removed.
- Eligible dependent tasks may move earlier.
- Nothing is pulled earlier automatically.

The PM chooses Confirm or Reject.

## 16. Confirmed proposal

Confirming:

- Applies proposed downstream dates.
- Moves allocations with `inherits_task_dates = true`.
- Leaves manually overridden allocation ranges unchanged and warns if they fall outside new task dates.
- Updates current project end.
- Leaves baseline unchanged.
- Records a Confirmed change.

## 17. Rejected proposal

Rejecting:

- Saves Actual end and 100% completion.
- Keeps downstream current planned dates.
- Keeps downstream allocations fixed.
- Flags the trigger or schedule At Risk.
- Leaves current project end unchanged.
- Records a Rejected change.

## 18. Allocation rules

- Allocation does not affect task duration or dependencies.
- Allocation start/end default to task planned dates.
- Hours are generated on working days only.
- A person may have multiple task allocations on the same date.
- Daily totals above capacity are warnings.
- Capacity warnings never change dates automatically.

## 19. Allocation movement

When a task moves:

- Inherited allocation start and end shift with the task.
- Hours per day do not change.
- Total effort normally remains unchanged.
- Manual allocation ranges do not move automatically.
- The proposal reports hours moved across dates and any new capacity warnings.

When a completed task ends early:

- Its allocation ends on Actual end.
- Planned hours after Actual end are removed.

## 20. Worked scenario: late finish

Initial schedule:

| Task | Dates | Dependency |
|---|---|---|
| Frontend | 21–25 Sep | None |
| Integration | 28–29 Sep | Frontend |
| UAT | 30 Sep–2 Oct | Integration |

Frontend Actual end is 30 Sep.

Temporary calculation:

- Integration starts 1 Oct.
- Integration ends 2 Oct.
- UAT starts 5 Oct.
- UAT ends 7 Oct.

The PM confirms:

- Current planned dates update.
- Inherited allocations move to the new task dates.
- Baseline remains unchanged.
- Change is logged.

## 21. Worked scenario: early finish

Initial schedule:

| Task | Dates | Dependency |
|---|---|---|
| Frontend | 21–25 Sep | None |
| Integration | 28–29 Sep | Frontend |

Frontend Actual end is 23 Sep.

Proposal:

- Frontend becomes Done at 100%.
- Frontend allocation after 23 Sep is removed.
- Integration may start 24 Sep.

The PM rejects:

- Integration remains 28–29 Sep.
- Integration allocations remain fixed.
- Frontend Actual end remains 23 Sep.
- Change is logged as Rejected.

