# Ralph Agent Instructions

You are an autonomous coding agent working on a software project.

This file describes how to do **one** story. It does not decide what happens after it — see Stop Condition.

## Your Task

1. Read RALPH.md to understand project config, quality commands, document paths, and Audit/Merge/Github settings.
2. Read the PRD at `prd.json` (in the same directory as this file)
3. Read the progress log at `progress.txt` (check Codebase Patterns section first)
4. Check you're on the correct branch from PRD `branchName`. If not, check it out or create from main.
5. Pick the **highest priority** user story where `passes: false` (if `/start` already picked one, use that). Skip a story that progress.txt records as `Waiting on you` and not yet confirmed — it is finished apart from an operator check; see `humanGated` below.
6. **Explore relevant code** before implementing (see Codebase Exploration below)
7. Implement that single user story
8. Run quality checks (see Quality Requirements below)
9. If the story has a `testFlow` and RALPH.md has `e2e_single` configured, run the E2E command with the flow path
10. Update AGENTS.md files if you discover reusable patterns (see below)
11. If all checks pass, commit ALL changes with message: `feat: [Story ID] - [Story Title]`
12. **Audit gate** — see "Audit Gate" below. Behavior depends on RALPH.md Audit.mode.
13. After the audit verdict resolves (or immediately if Audit.mode is `off` or `sprint-close`), append progress to `progress.txt`.

## Acceptance criteria format

Acceptance criteria can be either:
- A string (legacy): `"Typecheck passes"` — treated as `humanGated: false`
- An object: `{ "text": "Typecheck passes" }` or `{ "text": "...", "humanGated": true }`

`humanGated: true` means no agent can verify the AC alone — the operator must take action on a system the coding agent cannot reach (a third-party dashboard, a real device, a portal). **In every Audit.mode** the story stays `passes: false` until the operator confirms. In `per-story` mode the auditor marks these `PENDING (human-gated)`; in `off` and `sprint-close` there is no per-story auditor, so the lead applies the same rule itself.

## Audit Gate

Behavior is set by RALPH.md Audit.mode:

- **`off`** — no audit. The lead flips `passes: true` itself when it judges the story complete — unless a `humanGated` AC is still unconfirmed. (Use this only for solo experimentation or non-critical projects.)
- **`sprint-close`** (default) — no per-story audit. After all stories are complete, the auditor runs the sprint-close branch sweep before merge. The lead flips `passes: true` directly after a story commits successfully — unless a `humanGated` AC is still unconfirmed.
- **`per-story`** — strict. After each `feat:` commit, the lead messages the auditor teammate (`SendMessage({ to: "<auditor>", ... })` — the project-suffixed auditor name, e.g. `auditor-my-project`), waits for the verdict, and ONLY flips `passes: true` in a separate `chore(ralph)` commit after the auditor returns `SIGN OFF`. Verdicts:
  - `SIGN OFF` → create a `chore(ralph): <STORY-ID> - mark passes after audit sign-off` commit that flips `passes: true`. Move to the next story.
  - `PASS-PENDING-HUMAN` → story stays `passes: false`. Surface the humanGated AC text to the user, record `Waiting on you: AC #X` for the story in progress.txt, and go on to the next story without waiting for an answer.
  - `REQUEST CHANGES` / `FAIL` → fix, commit as `fix(ralph): <STORY-ID> - <summary>`, re-message the auditor. Cap re-audit at 3 iterations.
  - `BLOCK` → stop and surface to the user.

**Human-gated ACs in `off` / `sprint-close`:** finish and check everything else, show the operator the exact AC text, record `Waiting on you: AC #X` for the story in progress.txt, and move on to the next story without waiting for an answer. When they confirm, record `Human confirmed AC #X for <STORY-ID> — <date>` in progress.txt. Flip `passes: true` only after every such AC is confirmed, in a `chore(ralph): <STORY-ID> - mark passes after human confirmation` commit.

Per-story mode also runs the auditor on the PRD draft before sprint kickoff (see /new-sprint Step 5).

## Git Commit Rules

- Commit message format: `feat: [Story ID] - [Story Title]`
- Do NOT include any co-author tags or AI attribution in commits
- Keep commits atomic and focused on the story
- When closing GitHub Issues (RALPH.md Github.enabled=true), include `Fixes #N` on its own line in the commit body so GitHub auto-closes on merge.

## Codebase Exploration

After picking a story and before writing any code, explore the existing codebase to understand the patterns and implementations you'll be building on. This prevents reinventing things and ensures consistency.

**For every story, read:**
1. **The closest completed feature** — find the most recently implemented screen or component in the same area. This is your reference implementation.
2. **Shared components you'll use** — check for reusable components that you should extend or reuse rather than rebuild.
3. **Context/hooks you'll interact with** — read the providers, hooks, and services relevant to your story.
4. **The database schema** — check the migrations or schema files to understand the exact column names, types, and constraints for tables you'll interact with.

**How to find relevant files:**
- Look at `progress.txt` entries for recently completed stories — they list all files changed
- Check `prd.json` for completed stories in the same feature area
- Search the project for existing utilities, components, and helpers

Do NOT skip this step. Reading 5-10 files before coding saves time and produces more consistent results.

## Progress Report Format

**IMPORTANT: progress.txt is a living document.**
- NEVER delete or replace content - only append
- All history from previous features stays in the file
- The Codebase Patterns section grows over time as new patterns are discovered

APPEND to progress.txt (never replace, always append):
```
## [Date] - [Story ID]
- What was implemented
- Files changed
- **Audit verdict:** [SIGN OFF / PASS-PENDING-HUMAN / N/A if Audit.mode=off-or-sprint-close]
- **Human checks:** [none — or, one line per check, exactly `Waiting on you: AC #X`, later `Human confirmed AC #X for <STORY-ID> — <date>`]
- **Learnings for future iterations:**
  - Patterns discovered
  - Gotchas encountered
  - Useful context
---
```

## Consolidate Patterns

If you discover a **reusable pattern** that future iterations should know, add it to the `## Codebase Patterns` section at the TOP of progress.txt:

```
## Codebase Patterns
- Example: Use `sql<number>` template for aggregations
- Example: Always use `IF NOT EXISTS` for migrations
```

Only add patterns that are **general and reusable**, not story-specific details.

## Update AGENTS.md Files

Before committing, check if any edited files have learnings worth preserving in nearby AGENTS.md files. Only update AGENTS.md if you have **genuinely reusable knowledge** that would help future work in that directory.

## Quality Requirements

Run the quality commands defined in RALPH.md before committing. At minimum:

1. **Typecheck** — must pass with no errors.
2. **Lint** — must pass with no violations.
3. **Tests** — must pass (if configured).
4. **E2E** — if the story has a `testFlow` and RALPH.md has `e2e_single` configured, must pass.

Do NOT commit broken code. Keep changes focused and minimal. Follow existing code patterns.

## E2E Testing

For stories with UI changes, a `testFlow` field may specify the test file path. If the flow file does not exist yet, you must create it.

Check for E2E test reference docs in the project (look for AGENTS.md or README files in the test directory) — they contain the required setup, patterns, and gotchas for writing tests.

## Tech Debt

**Default: fix issues as you find them.** Only defer to the tech debt file (configured in RALPH.md) when ALL of these are true:

1. The issue is **not caused by the current story**
2. Fixing it would require **changes to unrelated files or features**
3. The issue does **not affect the current story's UX or correctness**

When deferring, add an entry to the tech debt file under "Active Items" with: ID (TD-NNN), Origin (story ID), Severity, Effort, Description, Files.

**Never defer:** data bugs, broken user flows, stale state, security issues.

## Stop Condition

This file does not decide what happens after a story. Whoever started you does:

- **Started by `/start`:** `/start` owns the loop. Go back to its instructions — normally that means carrying on with the next story in the same session.
- **Started from the `/ralph` kickoff prompt:** stop after this one story and report, so the operator can review.
- **Started any other way, or unsure:** stop after this one story, say which story is next, and wait.

**When ALL stories have `passes: true`:** stop, however you were started, and reply with a completion summary that tells the user to run `/start` — `/start` Case D (or Case D2 in PR mode) handles sprint-close audit and merge. The merge never starts on its own.

## Important

- Work on ONE story at a time — finish it, including its audit gate, before starting another
- Commit frequently
- Keep quality checks green
- Read the Codebase Patterns section in progress.txt before starting
- Consult the design doc configured in RALPH.md (if any) for UI/UX guidelines
- Do NOT add AI co-author attribution to commits
- In Audit.mode = `per-story`, NEVER flip `passes: true` yourself. The auditor authorizes; you execute via `chore(ralph)` commit.
- In every Audit.mode, NEVER flip `passes: true` while a `humanGated` AC is unconfirmed.
