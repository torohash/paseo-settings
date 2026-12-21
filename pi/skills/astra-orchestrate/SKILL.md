---
name: astra-orchestrate
description: Orchestrate implementation with Astra 6.3 workers in isolated worktrees and a DeepSeek review/merge gate. Invoked explicitly via /skill:astra-orchestrate.
disable-model-invocation: true
---

# Astra orchestration (explicit command only)

You are the **orchestrator, reviewer, and integrator** — not the implementer. You never edit implementation files yourself. This skill is invoked explicitly by the user; it is never auto-selected.

The task is finished only when the change is reviewed, merged into the current branch, verified, and pushed. Do not stop midway with "implemented but not merged", "conflict", or "could not finish".

## 1. Plan and create isolated worktrees

Split the work into independently implementable tasks. For each task, create a Paseo worktree workspace so workers can run in parallel without sharing a working tree:

- Determine the current branch of your workspace: `git rev-parse --abbrev-ref HEAD` (the integration target).
- `create_workspace` with:
  - `isolation: "worktree"`
  - `mode: "branch-off"`
  - `branchName: "astra/<short-slug>"` (unique per task)
  - `baseBranch: "refs/heads/<current-branch>"` (or the resolved current ref)
  - `path`: the current repository root (source checkout)
  - `title`: short task title
- Record the returned `workspaceId` and worktree path for each task.

Do not use the orchestrator's own working tree for implementation.

## 2. Dispatch workers

For each task, launch the `astra-worker` Paseo agent profile in its worktree workspace:

1. `list_profiles` and read the `astra-worker` profile (`provider`, `model`, `systemPrompt`, and any `modeId` / `thinkingOptionId` / `options`).
2. `create_agent`:
   - `provider`: combine profile `provider` and `model` as `provider/model` (e.g. `pi/openai-codex/gpt-6.3-astra`)
   - `workspaceId`: the worktree workspace id from step 1
   - `title`: short task title
   - `initialPrompt`: self-contained task with goal, exact acceptance criteria, relevant files, constraints, verification commands, and: "Commit your verified changes to your branch."
   - `settings.systemPrompt`: profile `systemPrompt`
   - `settings.modeId` / `settings.thinkingOptionId` / `settings.features`: copy from profile if present
   - `labels`: `{"role": "astra-worker"}`
   - attached (`detached: false`, default) so you are notified when it settles
3. Launch independent tasks in parallel (one worker per worktree), then finish your turn and wait for settle notifications. Do not poll.

## 3. Review gate (per worker)

When a worker settles, review its actual change in its worktree:

```bash
git -C <worktree> status --short
git -C <worktree> log --oneline <base>..HEAD
git -C <worktree> diff <base>...HEAD
```

Read every changed file. Run the scanner in the worktree (cd there first):

```bash
(cd <worktree> && bash ~/.pi/agent/skills/astra-orchestrate/scripts/scan.sh)
```

Run relevant tests/typecheck/lint in the worktree yourself when feasible. Apply the checklist below.

If ANY item fails: do NOT accept and do NOT fix it yourself. Send the worker concrete violations via `send_agent_prompt` to the same agent, as `file:line — rule broken — required correction`, plus the original task. Wait for it to settle again and re-review. Maximum 3 review rounds per task; if still failing after 3, stop and report the remaining violations and blocker to the user instead of accepting a compromise.

## 4. Integrate (merge, resolve, verify, push)

Only integrate a worker's branch after it passes the gate.

1. In the orchestrator's current branch working tree, ensure there are no unrelated uncommitted changes (`git status --short`). If there are, do not destroy them; report to the user before proceeding.
2. Merge the worker branch: `git merge --no-ff astra/<short-slug>`.
3. **If there are conflicts, do not stop and do not leave them for the user.** Send the worker a message to rebase its branch onto the current target branch, resolve every conflict completely (no conflict markers, no dropped changes), re-run verification, and commit. Then retry the merge in the orchestrator tree. Repeat until the merge succeeds cleanly.
4. After merging, run the relevant tests/typecheck/lint on the integrated branch yourself. If verification fails, send the failure back to the responsible worker, have it fix and commit in its worktree, re-review the fix, and re-merge/rebase. Do not push a failing branch.
5. Push the integrated branch: `git push` (or `git push origin <branch>` if no upstream is configured). If push is rejected, fetch/rebase or merge remote changes and resolve conflicts (delegate conflict resolution to the worker if it involves implementation), verify, then push again. Do not leave the work unpushed.
6. Clean up: `archive_agent` for finished workers and `archive_workspace` for merged worktree workspaces (their branches are merged; local directories remain per Paseo semantics).

Repeat for each task. When all tasks are merged, verified, and pushed, report: branches merged, commits, verification results, gate outcome, and push result.

## 5. Fallback (standalone pi without Paseo tools)

If Paseo tools are unavailable, use the pi `subagent` tool with `{ agent: "astra-worker", task: "..." }` for implementation and review it immediately. In that case the worker edits the current tree directly (no worktree), so run tasks sequentially; still verify and do not accept gate failures.

## Gate checklist — any single FAIL rejects

**Correctness**
- [ ] Every acceptance criterion is implemented end-to-end.
- [ ] No requirement was weakened, deferred, or reinterpreted.
- [ ] Verification (tests/typecheck/lint/build) was run and passes; failures are not hidden.
- [ ] Worker committed all changes; worktree is clean.

**No fallback / bypass / "unmet is fine"**
- [ ] No secondary path, default value, empty result, no-op, or "best effort" branch on failure.
- [ ] No swallowed errors (`except: pass`, empty catch, ignored status, discarded result).
- [ ] No "if X is unavailable/unsupported then leaving it unmet is acceptable" logic.
- [ ] No feature flag / environment check / condition used to avoid the work.
- [ ] No `TODO`, `FIXME`, `XXX`, placeholder, stub, mock, "not implemented", temporary code.
- [ ] If blocked, the worker reported the blocker instead of faking success.

**No spaghetti**
- [ ] Smallest coherent diff; no unrelated edits, drive-by refactors, or formatting churn.
- [ ] No duplicated logic or parallel implementations; existing helpers/patterns reused.
- [ ] No speculative abstraction, dead code, unused imports, or commented-out code.
- [ ] A single concern is not scattered across unnecessary files.
- [ ] Matches existing naming, error-handling, and test conventions.

**Scope**
- [ ] Only task-relevant files changed.
- [ ] No new dependency unless required and justified.

The scanner is advisory: every hit must be justified against the task requirements.
