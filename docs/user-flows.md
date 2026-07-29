# Project Planner — User Flows

## 1. Primary navigation

```text
Projects
  └─ Project Workspace
       ├─ Timeline
       ├─ Allocation
       └─ Change Log
```

Dialogs are used for:

- Create Project
- Task editing
- Fix Plan
- Schedule Impact resolution
- Export
- Complete Project

## 2. Create and plan a project

1. PM opens Projects.
2. PM selects Create Project.
3. PM enters the project name, start date, optional target date, and calendar.
4. Application creates a Planning project and opens its Timeline.
5. PM adds phases in delivery order.
6. PM adds tasks within phases.
7. PM optionally adds one level of subtasks beneath tasks.
8. PM selects task dates by dragging on the timeline or entering dates in the task dialog.
9. PM sets each task's dependency or manual start.
10. PM adds owners and people allocations.
11. Application recalculates the draft schedule after every relevant edit.
12. PM reviews the calculated project end, target variance, and capacity warnings.
13. PM selects Fix Plan.
14. Application validates and summarizes the plan.
15. PM confirms.
16. Application stores the baseline and changes the project to Active.

## 3. Add a task

### From Add Task

1. PM selects Add Task.
2. Task dialog opens.
3. PM enters the task name, phase, owner, dependency, and dates or duration.
4. PM optionally adds people allocations.
5. PM saves.
6. Application validates the task and recalculates the Planning schedule.

### From timeline drag

1. PM drags from date X to date Y on an empty row within a phase.
2. Task dialog opens with Start and Planned end populated.
3. PM completes the remaining details.
4. PM saves.
5. Task appears within the phase.

## 4. Allocate people to a task

1. PM opens a task.
2. PM selects Add Person in People Allocation.
3. PM selects a person and optional role.
4. Allocation dates default to the task's current planned dates.
5. PM enters hours per day.
6. Dialog recalculates total task effort.
7. PM may narrow the allocation date range.
8. PM saves.
9. Allocation tab reflects the derived daily demand.
10. Task duration remains unchanged.

## 5. Run a team status meeting

1. PM opens an Active project.
2. Timeline opens at the current date.
3. PM expands the relevant phases.
4. PM works down the task rows with the team.
5. PM opens each relevant task.
6. PM updates Progress, Task health, or Actual end.
7. Saving a normal progress update refreshes the darker Gantt fill.
8. Entering Actual end sets Progress to 100 and execution status to Done.
9. If Actual end equals Current planned end, the task saves without a schedule decision.
10. If it differs, the Schedule Impact resolution appears.

## 6. Resolve late completion

1. PM enters an Actual end later than Current planned end.
2. Application recalculates the full downstream graph in memory.
3. Application identifies only tasks whose proposed dates actually change.
4. Application recalculates inherited allocation dates.
5. Application identifies resulting daily-capacity warnings.
6. PM reviews old and proposed task dates, project end, and allocation consequences.
7. PM chooses:
   - Shift dependent tasks; or
   - Keep dependent dates.
8. Application commits the selected outcome atomically.
9. Change Log records the decision and details.

## 7. Resolve early completion

1. PM enters an Actual end earlier than Current planned end.
2. Application sets the task to Done and Progress to 100.
3. Application removes any remaining planned allocation for the completed task after Actual end.
4. Application proposes pulling eligible dependent work earlier.
5. PM chooses:
   - Pull dependent tasks earlier; or
   - Keep dependent dates.
6. No dependent task moves without confirmation.
7. Change Log records the decision.

## 8. Keep dependent dates

1. PM selects Keep Dependent Dates.
2. Actual completion remains saved.
3. Trigger task remains Done at 100%.
4. Downstream current planned dates stay unchanged.
5. Downstream allocations stay unchanged.
6. Trigger task or schedule is flagged At Risk.
7. Change is stored as Rejected.
8. PM may use Review Again from the Change Log later.

## 9. Revise an active plan

1. PM attempts to change structure, duration, dependency, or planned start on an Active project.
2. Application starts a Revise Plan flow.
3. Proposed dates and allocations are calculated without changing the current plan.
4. PM reviews the impact.
5. PM confirms or cancels.
6. A confirmed revision updates the current plan but not the baseline.
7. Change Log records the revision.

## 10. Review allocations

1. PM opens Allocation.
2. Application shows hours per person per working day.
3. PM changes the date range if needed.
4. PM expands a person to see contributing tasks.
5. Hours above daily capacity are highlighted.
6. PM may open a contributing task and change its allocation.
7. The application never moves task dates automatically.

## 11. Export for Resource Planner

1. PM opens Allocation.
2. PM selects a project and date range.
3. PM selects Export.
4. Application validates that every allocation maps to an active person.
5. Application generates one row per date, person, task, and allocation.
6. PM downloads the CSV.

Export columns:

- Date
- Person ID
- Person name
- Project ID
- Project name
- Phase
- Task ID
- Task name
- Role
- Planned hours

## 12. Explain a schedule change

1. PM opens Change Log.
2. PM locates the trigger task or date.
3. PM opens the change entry.
4. Application shows the previous dates, proposed or applied dates, downstream chain, allocation movement, decision, and PM note.

## 13. Complete a project

1. PM selects Complete Project.
2. Application checks for incomplete tasks, open milestones, missing actual ends, and unresolved rejected changes.
3. PM resolves items or records a completion note.
4. PM confirms.
5. Project becomes Complete and read-only by default.
6. Project remains accessible from Projects.

