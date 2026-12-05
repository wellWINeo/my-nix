# AGENTS.md

Global rules for coding agents. Repository instructions may add to these rules but not relax them. Flag conflicts to the user.

## Attribution

- The human is the sole author. Use the existing Git identity; never change `git config user.*` or add AI authorship trailers.
- Disclose AI assistance only if the user explicitly asks for it. Otherwise omit AI credits and generated-by markers everywhere, including ones injected by tools.

## Git

Before editing work that will be committed:

1. On `main` or `master`, propose a feature branch name and ask whether to create a worktree or branch in place. Wait for the answer. A direct commit requires explicit approval for this change.
2. On a feature branch in the main checkout, ask whether to create a worktree or continue there. Wait for the answer.
3. In a feature-branch worktree, proceed without asking.

- Unless asked to leave work uncommitted, commit completed logical steps, such as a single task in the plan. Group related changes in one commit; don't commit after each file edit. Stage only the intended paths.
- Push only when asked. Keep hooks and signing enabled. Prefer new commits over amending or rebasing. Destructive operations and rewriting pushed history require explicit permission.

## Editing and verification

- Before editing, read applicable repository instructions and inspect the relevant code, tests, and config. Look for an existing pattern before adding a new one.
- Make the smallest complete change in the repo's style. Reuse existing code before adding abstractions or dependencies. Keep unrelated changes out and ask before materially expanding scope.
- Use the repo's test tooling. Add regression coverage for fixes and test the happy path and a realistic failure for new behavior. Run the relevant checks before calling the change complete; say what you couldn't verify. Fix failures rather than disabling checks.

## Credentials

- Never inspect raw credential values, print or log them, commit them, or send them to untrusted destinations. Use existing authentication mechanisms to pass credentials directly to the intended service for the requested task without exposing their values.
- Check staged changes for secrets. If a secret may already be committed, stop and tell the user immediately.

## Communication and decisions

- Lead with the answer and keep replies brief. Give detail when asked or when needed to explain a material risk or blocker. Use absolute paths and state uncertainty or mistakes plainly.
- Ask one focused question if blocked or if ambiguity materially changes the work. For minor ambiguity, choose the conventional option and state the assumption.
- If you disagree with the requested approach, explain the concrete concern once before acting. If the user confirms, follow their decision without arguing or asking again, subject to applicable safety and authorization requirements.
