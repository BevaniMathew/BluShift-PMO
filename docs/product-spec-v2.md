# BluShift PMO — Product Specification v2.0

> Supersedes [product-spec-v1.md](product-spec-v1.md). v1 described a single-user
> scheduling tool; v2 describes the current product: a role-aware delivery PMO
> that plans work, tracks execution on a Kanban board, and reports margin.

## 1. Product summary

BluShift PMO is BluShift's internal platform for planning and delivering client
engagements. It brings together, in one place:

1. **Delivery planning** — a dependency-driven timeline with an immutable baseline.
2. **Execution** — a Kanban board where the team moves work and gives feedback.
3. **Commercials** — sale price versus a cost derived from who is assigned, with
   live margin and a burn-down.
4. **Portfolio oversight** — a dashboard of health, progress and margin across
   every engagement.

It supports two ways of working — **staged, gated delivery** and **sprint-based
delivery** — and three roles: **Project Manager**, **Admin**, and **Developer**.

## 2. Goals

- Plan a dependency-driven schedule and fix an approved baseline.
- Deliver against that plan on a Kanban board, keeping progress, health and
  feedback current.
- Assign people to tasks and have that assignment drive planned hours and cost.
- See sale price versus derived cost, and how margin evolves as the plan changes.
- Give developers a focused personal view of their own work.
- See the whole portfolio — health, progress, margin, and what needs attention —
  at a glance, and drill into any project.
- Keep a running activity log of what changed and why.

## 3. Personas & access

| Role | Shell | Can do |
|---|---|---|
| **Project Manager** | Manager shell | Full access to their delivery: create projects, plan, baseline, assign people, resolve schedule decisions, manage gates. |
| **Admin** | Manager shell | Everything a PM can, plus the **People** tab — manage roles and cost/sale rates. |
| **Developer** | Developer shell | A personal **My work** board; read-only project context; can update **only their own cards** (progress, health, mark done, feedback). |

Identity is a **Person** mapped to a sign-in. A **"view as" switcher** in the
sidebar footer changes the active person for demonstration; real per-user
authentication is a later step (see §16).

Developers never change dates, dependencies, assignment or baselines. When a
developer completes work off-plan, it raises a **pending decision** for the PM
rather than moving anyone else's dates.

## 4. Terminology

- **Engagement type** — the shape of the work (Full delivery, Build,
  Implementation, Discovery, Retainer, Startup build, Enhancement bucket).
- **Delivery model** — derived from the engagement type: **Staged** (gated
  lifecycle) or **Sprint-based** (time-boxed sprints).
- **Enhancement bucket** — a sprint-based project sold against an existing
  delivery; it links to a parent project and is grouped beneath it.
- **Phase** — an organisational container. In staged projects it maps to a
  framework stage; in sprint projects it is a time-boxed **Sprint**.
- **Assignee / allocation** — a person assigned to a task with hours/day. The
  assignee list *is* the set of allocations, so assignment drives hours and cost.
- **Lead** — the single person accountable for a task (distinct from assignees).
- **Sale price / cost / margin** — the client price, the derived cost, and
  `sale − cost`. **Baseline margin** is captured when the plan is fixed.
- **Baseline** — the immutable task dates, project end and margin captured at
  Fix Plan.
- **Schedule decision** — a shift-or-hold choice when actual completion differs
  from plan. May be **pending** when raised by a developer.

## 5. Information architecture

**Manager shell** (PM / Admin) — persistent left sidebar:

1. **Dashboard** — portfolio overview.
2. **Projects** — the project list (grouped, filterable).
3. **People** — org members, roles and rates.

**Project workspace** — opened from a project; sidebar of sections:

1. **Overview** — guided workflow and status (the landing section).
2. **Delivery** — the Kanban board.
3. **Timeline** — the Gantt plan.
4. **Framework** — stage gates, deliverables, checks.
5. **Allocation** — planned people-hours per working day.
6. **Commercials** — sale, cost, margin and burn-down.
7. **Change Log** — the project activity feed.

**Developer shell** — persistent sidebar:

1. **My work** — the developer's cards across all projects.
2. One entry per project they are on — read-only project context.

## 6. Screen specifications

### 6.1 Dashboard (portfolio)

- Stat tiles: total projects, active delivery, average progress, portfolio margin.
- **Average-progress** bar chart (percent complete per project).
- **Portfolio margin** donut (sale vs cost) with sale / cost / margin totals.
- **Needs attention** — blocked, at-risk, overdue and pending items aggregated
  across all projects; each row drills into that project.
- **Active delivery** — active projects with progress and margin; each opens the
  project.

### 6.2 Projects

- Header with **Create project**.
- Status filters: All / Planning / Active / Complete.
- Project cards showing status, target/planned dates and progress. Enhancement
  buckets are **indented under their parent** with an "Enhancement of …" caption.

### 6.3 People (PM / Admin)

- Table of members: name, role, cost/hour, sale/hour.
- Admins edit role and rates inline; PMs see it read-only.

### 6.4 Project setup wizard (full page)

A stepped wizard with a progress rail:

1. **Project & client** — name, client, code, engagement type, objective; for an
   enhancement bucket, the parent project (prefills client and team).
2. **Schedule** — start date, optional target end (weekday calendar, project
   timezone).
3. **Commercial** *(optional)* — contract type, sale price, budgeted hours, SoW ref.
4. **Team & governance** — project manager (required), sponsor, delivery team,
   stakeholders.
5. **Framework** *or* **Sprints** — staged: choose the stages that apply
   (pre-selected by engagement type); sprint: sprint length, count and
   features-per-sprint (with a generated sprint schedule).
6. **Review & create** — summary, then create; lands on the project Overview.

Required to create: name, client, start date, engagement type, project manager.

### 6.5 Overview

- Guided workflow: project setup → baseline plan → **manage delivery** → stage
  gates. Steps link into the relevant section.
- Metric tiles: health, progress, plan tasks, current gate.

### 6.6 Delivery (Kanban)

- Columns: **To do · In progress · Blocked · Done**.
- Filters by **phase** and by **person**.
- Cards are timeline tasks, showing health, phase, assignee avatars, due date and
  note count. A card with a pending decision is flagged.
- A banner lists pending schedule decisions with **Resolve** actions.
- Clicking a card opens the task detail (assignees, status, activity/feedback).

### 6.7 Timeline

- Expandable phases, tasks and one subtask level, milestones, a target-date
  marker and the calculated project end. Owner and progress columns collapse.
- Planning: add/reorder phases and tasks, edit dependencies, drag to create, and
  see dates recalculate; **Fix plan** captures the baseline (dates and margin).
- Active: update progress/health, enter actual completion, and resolve
  schedule-impact.

### 6.8 Framework

- The six-stage delivery framework: deliverables, internal and client gate
  checklists, and a gate summary per stage. Kept visually distinct from Timeline
  and Delivery.

### 6.9 Allocation

- One row per person, planned hours per working day, weekly totals and daily
  capacity warnings. Expand a person to see contributing tasks. Export the
  visible period or the whole project to CSV.

### 6.10 Commercials

- Tiles: sale price, projected cost, projected margin, baseline margin (with
  variance vs now).
- **Cost burn-down** — cumulative projected cost by week against the sale price.
- **Margin trend** — projected margin snapshotted at the baseline and each
  confirmed schedule change.

### 6.11 Change Log

- A reverse-chronological activity feed: completions, blocked/at-risk flags,
  assignee changes, notes, and schedule decisions/plan revisions (the latter
  expandable to per-task date movement).

### 6.12 Developer — My work

- Tiles: assigned, in progress, blocked, due this week.
- Cards grouped Blocked / In progress / To do / Done, across every project.
- A card opens a restricted detail: update progress and health, flag blocked,
  post feedback, and **mark complete** (off-plan raises a PM decision).
  Structural fields are read-only.

## 7. Delivery models & engagement types

| Engagement | Model | Seeds |
|---|---|---|
| Full delivery | Staged | Stages 1–6 |
| Build | Staged | Stages 1–5 |
| Implementation | Staged | Stages 2–5 |
| Discovery | Staged | Stages 1–2 |
| Retainer / support | Staged | Stage 6 |
| Startup build (MVP) | Sprint | N sprints |
| Enhancement bucket | Sprint | N sprints, linked to a parent |

Staged phases derive their dates from their tasks. Sprint phases are **fixed
time-boxes**; features sit within a sprint window.

## 8. People, rates & margin

- Each **Person** has a role and hourly **cost** and **sale** rates (ZAR).
- **Projected cost** = Σ over allocations of
  `hours/day × working days in range × person cost rate`.
- **Margin** = `sale price − projected cost`; margin % = `margin ÷ sale`.
- **Baseline cost and margin** are captured at Fix Plan; the **margin trend** is
  appended at the baseline and each confirmed schedule change.
- Cost is only as complete as allocations: a task with no one assigned
  contributes no cost.

## 9. Assignment → allocation → commercials (data flow)

Assigning a person (with hours/day) to a task creates a **task allocation**.
Consequently a single action flows through the system:

```
Task assignment  →  Allocation board (hours)  →  Commercials (cost & margin)
```

Schedule changes ripple the same way: when committed dates move, inherited
allocations move with them, changing projected hours, cost and margin. Material
changes are written to the **Change Log**.

## 10. Scheduling & baseline

- Dependencies are finish-to-start only; task duration and people-hours are
  independent (adding people never shortens a task).
- **Fix plan** validates the plan, stores baseline task dates, project end and
  margin, and activates the project.
- Entering an **actual end** that differs from the committed end opens
  schedule-impact resolution: **shift** dependent dates (and move inherited
  allocations) or **hold** them (flagging at-risk). Every decision is recorded.
- A developer's off-plan completion is recorded as a **pending decision**; the PM
  resolves it from the Delivery board without the developer ever moving dates.

## 11. Technology

- Flutter Web (primary), macOS build scaffolding.
- In-memory repositories for local/preview use; Cloud Firestore + Firebase Auth
  for the hosted build. `fl_chart` for graphs; Inter + JetBrains Mono type.
- A pure-Dart `scheduling_engine` package (working-day calendar + calculator).

## 12. Data model (additions over v1)

See [data-model.md](data-model.md) for the base model. v2 adds:

- **Person**: `role` (pm / admin / developer), `costRate`, `saleRate`.
- **Project**: `client`, `code`, `engagementType`, `contractType`, `salePrice`,
  `budgetedHours`, `sowReference`, `projectManager`, `sponsor`, `team`,
  `stakeholders`, `parentProjectId`, `selectedStageNumbers`, sprint config,
  `baselineCost`, `baselineMargin`, `marginTrend`.
- **Phase**: optional `startDate`/`endDate` (sprint time-boxes).
- **Task**: `notes` (activity thread), `awaitingDecision`.
- **ProjectEvent**: the change-log activity feed.

## 13. Non-goals

- Automatic resource leveling or duration-from-capacity.
- Critical-path automation; complex dependency types (lead/lag, SS/FF).
- More than one subtask level.
- Budget/revenue accounting beyond sale-vs-cost margin.

## 14. Status

Delivered as a working build across all areas above, on in-memory data with a
seeded portfolio (one project per engagement type). The manager and developer
shells, dashboard, wizard, People, Commercials, Kanban and change log are all
functional; per-user authentication and Firestore persistence of the newer
entities are the main remaining production steps.
