# Contributing to the Chainabit CLI

Thank you for helping improve the Chainabit CLI! 🙌

## How this repository works

The Chainabit CLI **source code is private**. This public repository exists for:

- **Distribution** — releases are published to npm as the [`chainabit`](https://www.npmjs.com/package/chainabit) package.
- **Issue tracking** — bug reports and feature requests.
- **Changelog & releases** — the public history of what changed.

Because the source is private, we do **not** accept pull requests that modify
the CLI's behavior or code. We **do** welcome:

- High-quality bug reports
- Well-scoped feature requests
- Documentation/README fixes in this repository
- Reproductions that help us debug

## Filing a great bug report

Use the [bug report template](https://github.com/chainabit/cli/issues/new?template=bug_report.yml) and include:

1. CLI version — `chainabit --version`
2. Node.js version — `node --version`
3. Operating system
4. The exact command you ran (redact any tokens / secrets)
5. What you expected vs. what happened
6. Output with `--json` where relevant, or a screenshot

> ⚠️ **Never paste tokens, API keys, or secrets** into an issue. Redact values
> like `cbt_live_...`. See [SECURITY.md](./SECURITY.md) for vulnerability reports.

## Requesting a feature

Use the [feature request template](https://github.com/chainabit/cli/issues/new?template=feature_request.yml) and describe the problem you're trying to solve, not just the solution you have in mind.

## Release typing

The npm version is computed from commit types, so the type must say what changed
(`scripts/check-release-typing.mjs`, enforced on every pull request and before every release):

- A commit that changes `bin/chainabit.cjs` is `fix:` (patch) and carries a `Release-note: <what a user sees>`
  footer, also when it adds a command or flag: the project raises the version in the smallest step only, so
  `feat:` (minor, which would also need a `Feature: <what is new>` footer) is not used.
  `chore:`/`docs:`/`test:`/`ci:` cannot change the bundle.
- A breaking change (`!` or `BREAKING CHANGE`) is a major release and needs `Breaking-approved-by: <name>`.
- Every other commit is a Conventional Commit with a known type.

## Workflow (GitHub Flow)

`main` is the only long-lived branch. There is no `development` branch.

1. Branch from the latest `main`: `git fetch origin && git switch -c <type>/<short-description> origin/main`
   (`<type>` is a Conventional Commit type such as `feat`, `fix`, `docs` or `chore`).
2. Commit in small steps. Update your branch with `git fetch origin && git rebase origin/main`; do not merge
   `main` into it.
3. Open a pull request into `main`. Its title must be a Conventional Commit (`docs: fix the quickstart`), and
   its description should say `Closes #<issue>`.
4. After CI is green a maintainer merges with **Squash and merge**. Your branch is deleted automatically.

A merge to `main` can publish a release: the pull request title decides the version (`fix:` patch, `feat:` minor), and a documentation-only change (`docs:`, `chore:`) never releases.
The release pull request sets package.json `version` to the version the bundle reports, so no follow-up version pull request is needed.

## Documentation contributions

The user-facing documentation lives in the [chainabit-org/docs](https://github.com/chainabit/docs) repository and accepts pull requests. README fixes in this repository are also welcome.

## Code of Conduct

By participating you agree to abide by our [Code of Conduct](./CODE_OF_CONDUCT.md).
