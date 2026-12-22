# Chainabit CLI — agent instructions

Public distribution repository of the `@chainabit/cli` npm package. The CLI source is **private**
(`chainabit-api/apps/cli`); this repository holds the built bundle, the release and safety gates, the tests of
the shipped contract and the package's public documentation. Behaviour changes are made in the private source
and synced here, never edited into the bundle by hand.

Follow the workspace root contract (`../AGENTS.MD`) first; this file overrides it where it names a rule
(the git workflow below, and `main` as the base branch).

## Layout

| Path | Owns |
|---|---|
| `bin/chainabit.cjs` | The built bundle, synced from the private source. Never hand-edit |
| `scripts/` | `check-dist-safety`, `check-release-typing`, `release-gate` |
| `test/` | `node:test` suites for the command inventory, behaviour contracts, release typing and gate |
| `acceptance/` | Acceptance receipts and screenshots (evidence, not source) |
| `.releaserc.json`, `CHANGELOG.md` | semantic-release configuration, and the changelog that points to the GitHub releases it writes |
| `install.ps1`, `install.sh` | Windows and macOS/Linux installers, served from `main` |

## Verify

```bash
npm install --omit=dev --no-package-lock
npm test                       # command paths, behaviour contracts, release typing, release gate
npm run safety:check           # nothing private in the distributed files
node scripts/check-release-typing.mjs origin/main HEAD   # commit types match what changed
```

## Public boundary

This repository is public. Never commit tokens, private source paths, customer data or internal
hostnames. Read every screenshot and receipt for local paths, usernames and account names before committing
(`acceptance/`).

## Git workflow (GitHub Flow)

`main` is the only long-lived branch and is always releasable. There is no `development` branch and
no separate branching document: this section is the whole policy.

* Branch from the latest `main`: `git fetch origin && git switch -c <type>/<short-description> origin/main`.
  `<type>` is a Conventional Commit type (`feat`, `fix`, `docs`, `chore`, `refactor`, `perf`, `test`,
  `ci`, `build`); the rest is lowercase kebab-case.
* Keep the branch current with `git fetch origin && git rebase origin/main`. Never `git merge origin/main`
  into it, never a merge-style `git pull`, never the GitHub "Update branch" merge button. Force-push only
  your own branch, with `--force-with-lease`.
* Open a pull request into `main`. The PR title is a Conventional Commit (CI checks it) because it becomes
  the squash commit, and the body says `Closes #<issue>`.
* Merge with **Squash and merge** once CI is green. The head branch is deleted automatically. `main` stays
  linear: no merge commits, no direct pushes, no force-push.
* Agents work in a worktree created from `origin/main` and open a pull request; they never push to `main`.

## Release

Every push to `main` runs `publish.yml`: the command tests, the distribution safety check, the release gate
and the documentation contract, then semantic-release. The commit type decides the version: `fix` and `perf`
are a patch, `feat` a minor, `!` or `BREAKING CHANGE` a major; `docs`, `chore`, `test`, `ci`, `build` and
`refactor` never release. Owner policy: every bundle release is `fix:` (patch), also for a new command or flag;
`feat:` and `!` are not used. A commit that changes `bin/chainabit.cjs` must be `fix`, `perf` or `feat`
(`scripts/check-release-typing.mjs`, enforced on every pull request), so the PR title has to say what changed.
Do not run `release` by hand for routine releases.
