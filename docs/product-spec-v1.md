# Project Planner — Product Specification v1.0

## 1. Product summary

Project Planner is a standalone internal planning tool for BluShift. It gives a project manager the useful day-to-day parts of Microsoft Project without resource leveling, cost tracking, critical-path automation, or complex dependency types.

The application is operated by a project manager. Version 1 is intended for Bevani as the single approved user.

The product has two connected responsibilities:

1. Define and maintain the project schedule.
2. Describe the planned people-hours consumed by that schedule.

Task duration and people-hours are independent. Adding people or hours never automatically shortens a task.

## 2. Goals

- Build a dependency-driven plan before work starts.
- See the calculated project end date before committing to it.
- Fix the approved plan as an immutable baseline.
- Track progress from the same timeline used to build the plan.
- Preview the downstream effect of early or late completion.
- Require an explicit PM decision before dependent dates move.
- Record why committed dates changed.
- Capture planned hours per person per working day.
- Export daily demand for the Resource Planner.
- Keep project setup and team status updates lightweight.

## 3. Non-goals

- Multi-user roles and permissions.
- Task owners signing in to update their own work.
- Automatic resource leveling or task rescheduling from capacity.
- Automatically changing duration based on staffing.
- Leave and availability management.
- Budget, cost, or revenue tracking.
- Critical-path calculation or highlighting.
- Finish-to-finish, start-to-start, lead, or lag dependencies.
- More than one subtask level beneath a task.
- Drag-to-resize committed Gantt bars after the plan is fixed.

## 4. Product terminology

### Target date

The desired project completion date entered by the PM.

### Baseline

The immutable task dates and project end date captured when the PM fixes the plan.

### Current plan

The committed schedule currently being managed. It initially matches the baseline but may change after confirmed revisions.

### Proposed plan

A temporary recalculation displayed for review. It is not persisted as the current plan until the PM confirms it.

### Duration

The number of working days between a task's planned start and planned end, inclusive.

### Effort

The total planned person-hours assigned to a task. Effort does not determine duration.

### Owner

The person accountable for the task. The owner does not need to be one of the people allocated to perform the work.

### Allocation

A person's planned hours per working day on a task over a specified date range.

## 5. Information architecture

There are four primary screens:

1. Projects
2. Timeline
3. Allocation
4. Change Log

The Timeline, Allocation, and Change Log are tabs within a project workspace. Creation, editing, baseline confirmation, schedule-impact resolution, export, and completion use focused dialogs rather than separate screens.

## 6. Screen specifications

### 6.1 Projects

The starting screen lists projects by status:

- Planning
- Active
- Complete

Each project item displays:

- Name
- Status
- Target end date
- Current planned end date
- On-target or late indicator
- Overall completion
- Count of unresolved rejected schedule changes

Actions:

- Create project
- Open project
- View completed project
- Archive project

### 6.2 Create Project dialog

Fields:

- Project name
- Target end date, optional
- Project start date
- Working calendar
- Client or description, optional

The v1 calendar skips Saturdays and Sundays. Public-holiday configuration is deferred.

On confirmation, the PM enters the empty Timeline in Planning status.

### 6.3 Timeline

The Timeline is the primary planning and project-management workspace.

It displays:

- Expandable phases
- Tasks within phases
- One optional subtask level beneath tasks
- Planned task bars
- Progress fill inside task bars
- Milestone markers
- Target-date marker
- Current planned project end
- Optional Owner and Progress columns

Owner and Progress columns can be collapsed together to maximize timeline space.

#### Planning state

The PM can:

- Add, rename, reorder, and remove phases.
- Add tasks and subtasks.
- Drag across an empty task row to choose dates.
- Add work using an explicit Add Task action.
- Edit task details, dependencies, and allocations.
- Mark milestones.
- See dates recalculate while the draft is edited.
- Compare the calculated end with the target date.
- Fix the plan as a baseline.

Draft recalculation during Planning does not require confirmation because no baseline has been committed.

#### Active state

The PM can:

- Expand and collapse phases.
- Open tasks by selecting the name or Gantt bar.
- Update progress and task health.
- Enter actual completion.
- Review early or late completion effects.
- Confirm or reject downstream movement.
- Start a logged plan revision for structural changes.

The planned bar uses a light tint. A darker fill covers the percentage completed.

### 6.4 Task dialog

The same dialog is used for creating, planning, and managing a task.

Task fields:

- Name
- Phase
- Parent task, optional
- Type: Task, Subtask, or Milestone
- Owner
- Progress percentage
- Task health: On Track, At Risk, or Blocked
- Start date
- Planned end date
- Actual end date
- Dependency

People-allocation fields:

- Person
- Role, optional
- Allocation start
- Allocation end
- Hours per day

Allocation dates inherit task dates by default. Manually changed allocation dates are treated as overrides.

The dialog shows:

- Duration in working days
- Total planned effort in person-hours

Entering Actual end:

1. Sets Progress to 100%.
2. Sets execution status to Done.
3. Compares Actual end with Current planned end.
4. Opens the resolution section when the dates differ.

### 6.5 Fix Plan dialog

Before fixing a plan, the application validates it.

Blocking errors:

- Dependency cycle
- Task without a valid start source
- Task or subtask outside its phase
- Invalid parent-child relationship
- Milestone with non-zero duration
- Allocation end before allocation start

Warnings:

- Project ends after its target date
- Allocation falls outside task dates
- Person exceeds daily capacity
- Task has no owner

The summary displays:

- Target end
- Calculated end
- Task and milestone count
- Total planned person-hours
- Warning count

Confirmation stores baseline dates, initializes the current plan, and changes the project to Active.

### 6.6 Schedule Impact resolution

This appears inside the task dialog when Actual end differs from Current planned end and at least one downstream date could change.

It displays:

- Triggering task and variance
- Every downstream task whose dates actually change
- Old and proposed dates
- Old and proposed project end
- Allocation dates and hours moved into different days or weeks
- New capacity warnings caused by the proposal

Actions:

#### Shift dependent tasks

- Apply proposed downstream dates.
- Move inherited allocations with their tasks.
- Update current planned project end.
- Preserve baseline dates.
- Record a Confirmed change.

#### Keep dependent dates

- Save actual completion and 100% progress.
- Leave dependent dates and allocations unchanged.
- Flag the schedule or trigger task At Risk.
- Record a Rejected change.

Early completion uses the same flow and never automatically pulls dependent work earlier.

### 6.7 Allocation

The Allocation tab shows planned demand, not resource leveling.

It displays:

- One row per person
- Planned hours per working day
- Weekly totals
- Daily capacity warnings
- Expandable task contributions
- Project and date-range filters

Actions:

- Expand a person to see contributing tasks.
- Open a contributing task.
- Export the visible period.
- Export the entire project.

Exceeding capacity is a warning and never automatically moves a task.

### 6.8 Change Log

The Change Log is chronological and explains why committed dates moved or remained fixed.

Each entry displays:

- Detection date and decision date
- Triggering task
- Planned and actual completion
- Confirmed or Rejected decision
- Per-task old and new dates
- Old and new project end
- Allocation movement
- Capacity warnings introduced
- Optional PM note

Rejected changes provide Review Again.

### 6.9 Complete Project dialog

The application warns about:

- Incomplete tasks
- Open milestones
- Missing actual end dates
- Unresolved rejected changes

The PM may resolve the items or complete with a note. Completed projects are read-only by default and retain the Timeline, Allocation, and Change Log.

## 7. Overall progress

Task progress is entered manually from 0 to 100, except that entering Actual end sets it to 100 automatically.

Parent-task and project progress are duration-weighted rollups of non-milestone leaf tasks:

`sum(task duration × task progress) / sum(task duration)`

Milestones do not contribute weight.

## 8. Technology direction

- Flutter Web as the primary client.
- Firebase Hosting.
- Cloud Firestore for durable data.
- Firebase Authentication restricted to an approved Google account.
- Firebase App Check.
- A pure Dart scheduling-engine package.
- Firebase transactions or batched writes for confirmed schedule changes.
- Cloud Functions or scheduled infrastructure for backup/export support where required.

## 9. Offline behaviour

- Cached projects may be viewed offline.
- Uncommitted editing may be retained locally.
- Fixing a baseline and confirming or rejecting schedule shifts require a connection.
- The application must clearly indicate when committed changes cannot be saved.

## 10. Data protection and recovery

- Projects and tasks use soft deletion.
- Normal UI actions do not permanently delete project history.
- A project can be exported as JSON.
- Allocation data can be exported as CSV.
- Firestore backups are enabled before production use.

