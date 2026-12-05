---
name: my-implement
description: Review a written plan, then execute it with subagents.
disable-model-invocation: true
---

# Review and implement a plan

Run this workflow only when the user explicitly invokes `my-implement`. Start with the requested plan and its linked spec. A plan-only request is not permission to implement. Honor the repository's branch, worktree, and commit rules. Use native subagents; if unavailable, ask before switching execution modes.

## Pick models

Inspect the current registry and available effort settings. Use verified IDs, not guessed aliases. Treat these model names as examples, not required providers.

| Role | Model and effort |
| --- | --- |
| Plan reviewer | Fresh, read-only subagent on a stronger model than the planner if available: Opus → Fable, Terra → Sol, or Sol → Astra. If no stronger model is available, use the best available independent reviewer and disclose the fallback. |
| Implementer | For routine tasks, use a fast capable model (e.g. GPT-6 Luna, GLM-5.3 Flash, or Claude Sonnet) at **medium**. |
| Per-task reviewer | Fresh subagent on the same model as the implementer at **high**. |
| Final reviewer | Use a stronger model (e.g. Sol, Opus, or GLM-5.3); use Astra, Fable, or the strongest available equivalent for complex or high-risk work. |

If unsure about the tiers or supported effort, propose one concrete model/effort assignment and confirm it with the user before dispatching. Do not silently drop unsupported effort settings.

## Review before writing

Give the plan reviewer the plan, spec, and repo constraints. Check feasibility, task dependencies, scope, and how the work will be verified. Resolve blocking findings before dispatching an implementer. Update the plan with accepted fixes and re-review material revisions. Confirm with the user if a fix changes agreed scope or behavior.

## Execute and verify

Commit each completed task as one logical group before review. Record its starting and ending SHAs; never commit per file edit.

**If the user asks to leave changes uncommitted:** Agree on working-tree review before editing. In each implementer, fixer, and reviewer brief, including resumed agents, replace upstream commit instructions and required commit SHAs with an explicit no-commit rule and patch references. Review task and fix patches against their pre-edit snapshots and the final patch against the initial snapshot. Include new files; exclude pre-existing edits. Record patch references instead of commit ranges in the ledger. Do not use the commit-based review package or commit during setup or finish. Skip branch finalization, including SDD's handoff to `finishing-a-development-branch`: after the final patch review, report the outcome and leave the worktree and patch ledger in place.

1. **Simple plan with 1–3 steps:** Use one implementer for the whole plan, even if the steps are independent. Give it the workspace, edit boundaries, and verification criteria. Use `requesting-code-review` for the final review.
2. **All other plans:** Use `subagent-driven-development` for task briefs, ledger, and fix/re-review loops. This skill's model assignments, fresh spec-and-quality review per task, and user approval of material changes override conflicting SDD defaults. Respect dependencies and keep one writer per worktree. Use SDD's final review; don't dispatch a duplicate.

In either route, use the stronger final reviewer on the complete change. Verify findings and test results against the diff, address blockers, and recheck fixes. Report changes, checks, and unresolved findings. Push, publish, or merge only with separate authorization.
