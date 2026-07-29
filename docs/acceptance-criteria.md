# Project Planner — Acceptance Criteria v1

## 1. Projects

- [ ] PM can create a project with a name, start date, and optional target end date.
- [ ] Projects are visibly grouped or filterable by Planning, Active, and Complete.
- [ ] Each project shows target end, current planned end, and overall completion.
- [ ] Opening a project returns to its project workspace.

## 2. Hierarchy

- [ ] PM can create, rename, reorder, and soft-delete phases.
- [ ] PM can create tasks within a phase.
- [ ] PM can create one level of subtasks beneath a task.
- [ ] Application prevents subtasks from having children.
- [ ] Phases and parent tasks can be expanded and collapsed.
- [ ] Parent and phase dates roll up from their descendants.

## 3. Timeline planning

- [ ] PM can create a task using Add Task.
- [ ] PM can create a task by dragging from date X to date Y.
- [ ] Drag-selected dates populate Start and Planned end in the task dialog.
- [ ] Owner and Progress columns can be collapsed and restored.
- [ ] Timeline remains usable when optional columns are hidden.
- [ ] Milestones render differently from duration bars.
- [ ] Draft dates update after duration, dependency, or manual-start changes.
- [ ] A banner compares calculated project end with target end.

## 4. Working-day calculations

- [ ] One-day task starts and ends on the same working day.
- [ ] Saturday and Sunday are skipped.
- [ ] A successor starts on the first working day after its latest dependency ends.
- [ ] Multiple dependencies use the latest dependency end.
- [ ] A dependency on a parent waits for all subtasks.
- [ ] Cycle detection prevents an invalid plan from being saved or fixed.

## 5. Task dialog

- [ ] Selecting a task name or Gantt bar opens the same task dialog.
- [ ] Start, Planned end, and Actual end appear in the dialog rather than permanent timeline columns.
- [ ] PM can edit Owner, Progress, Task health, dependency, and dates.
- [ ] Dialog displays working-day duration.
- [ ] Dialog displays total planned effort.
- [ ] Saving progress updates the darker fill inside the planned Gantt bar.

## 6. Progress

- [ ] Progress accepts values from 0 through 100.
- [ ] Planned bar remains visible as a light tint.
- [ ] Darker fill occupies the entered completion percentage.
- [ ] Entering Actual end automatically sets Progress to 100.
- [ ] Entering Actual end automatically sets execution status to Done.
- [ ] Parent and project progress use duration-weighted leaf-task progress.
- [ ] Milestones do not distort weighted progress.

## 7. Baseline

- [ ] Fix Plan validates the complete dependency graph.
- [ ] Blocking validation errors prevent baseline creation.
- [ ] Target and capacity issues appear as warnings.
- [ ] Confirming Fix Plan stores baseline and current planned dates.
- [ ] Baseline dates remain unchanged after confirmed schedule revisions.
- [ ] Active structural edits use a preview-and-confirm revision flow.

## 8. Late completion

- [ ] Actual end later than planned opens a schedule-impact resolution.
- [ ] Resolution lists only downstream tasks whose dates actually change.
- [ ] Resolution shows old and proposed project end.
- [ ] Resolution includes movement of inherited allocations.
- [ ] Resolution reports newly introduced capacity warnings.
- [ ] Confirm applies proposed downstream dates atomically.
- [ ] Reject saves actual completion but preserves downstream dates.
- [ ] Reject flags the trigger or schedule At Risk.

## 9. Early completion

- [ ] Actual end earlier than planned opens the same resolution flow.
- [ ] Completed task's planned allocation after Actual end is removed.
- [ ] Dependent tasks never move earlier without PM confirmation.
- [ ] Confirm pulls eligible downstream tasks and inherited allocations earlier.
- [ ] Reject preserves downstream dates and allocations.

## 10. No silent changes

- [ ] Planning draft recalculation is clearly identified as uncommitted.
- [ ] Active current planned dates do not change without confirmation.
- [ ] Project current planned end does not change without confirmation.
- [ ] A stale `schedule_version` prevents overwriting a newer plan.
- [ ] Confirm and Reject both create audit entries.

## 11. People allocation

- [ ] PM can allocate multiple people to one task.
- [ ] Each allocation supports Person, Role, From, To, and Hours/day.
- [ ] Allocation dates default to task dates.
- [ ] PM can override allocation dates.
- [ ] Total task effort equals working allocation days multiplied by hours/day across people.
- [ ] Adding people or hours does not change task duration.
- [ ] Inherited allocations move when their task movement is confirmed.
- [ ] Manually overridden allocations do not move silently.

## 12. Allocation view

- [ ] Allocation tab shows hours per person per working day.
- [ ] PM can expand a person to see contributing tasks.
- [ ] Weekly totals are displayed.
- [ ] Daily totals above capacity are visibly flagged.
- [ ] A capacity warning does not automatically reschedule a task.
- [ ] PM can open a contributing task from the allocation view.

## 13. Resource Planner export

- [ ] PM can select a date range for export.
- [ ] Export contains one row per date, person, task, and allocation.
- [ ] Export contains stable person, project, and task IDs.
- [ ] Export includes project, phase, task, role, date, and planned hours.
- [ ] Weekends produce no allocation rows.
- [ ] Export reports unmapped or inactive people before download.

## 14. Change Log

- [ ] Change Log displays Confirmed and Rejected changes chronologically.
- [ ] Each change shows trigger, planned versus actual date, and decision.
- [ ] Each change retains per-task old, proposed, and applied dates.
- [ ] Allocation movement and capacity consequences are visible.
- [ ] Rejected changes provide Review Again.
- [ ] PM can add an optional decision note.

## 15. Completion

- [ ] Complete Project checks for incomplete tasks and milestones.
- [ ] Complete Project checks for missing actual ends and unresolved rejected changes.
- [ ] PM can complete with an explanatory note.
- [ ] Completed project becomes read-only by default.
- [ ] Completed Timeline, Allocation, and Change Log remain viewable.

## 16. Security and resilience

- [ ] Unauthenticated users cannot read or write project data.
- [ ] Only the approved Firebase UID can access v1 data.
- [ ] App Check is enabled in production.
- [ ] Material schedule decisions require an online connection.
- [ ] Projects and tasks are soft-deleted.
- [ ] Project JSON export is available.
- [ ] Firestore backup procedure is documented and tested before production.

## 17. Core automated test scenarios

- [ ] Inclusive one-day duration.
- [ ] Weekend crossing.
- [ ] Multiple dependencies with one later constraint.
- [ ] Parent rollup and dependency on parent.
- [ ] Direct dependency cycle.
- [ ] Indirect dependency cycle.
- [ ] Late completion with full downstream movement.
- [ ] Late completion masked by another dependency.
- [ ] Early completion confirmed.
- [ ] Early completion rejected.
- [ ] Allocation movement after confirmed shift.
- [ ] Manual allocation override remains fixed.
- [ ] Capacity warning after allocation movement.
- [ ] Stale schedule version rejects confirmation.

