# @chainabit/cli

[![npm](https://img.shields.io/npm/v/@chainabit/cli?color=489779&label=npm)](https://www.npmjs.com/package/@chainabit/cli)
[![node](https://img.shields.io/node/v/@chainabit/cli?color=489779)](https://nodejs.org)
[![docs](https://img.shields.io/badge/docs-docs.chainabit.com-489779)](https://docs.chainabit.com/en/cli)

The official Chainabit CLI — a terminal control plane for workspaces, chains, AI, and connectors.

<p align="center">
  <img src="https://raw.githubusercontent.com/Chainabit/cli/main/public/chainabit-shell.gif" alt="The chainabit interactive shell: Chao checks the workspace for open tasks with a tool call and answers" width="900">
</p>

Run `chainabit` to open the interactive shell and work with Chao, the Chainabit AI,
in your terminal: it reads your workspace, runs tools, and, in a folder you trust,
works with files and programs on your computer after asking you first. Every
other command works the same from a script, with `--json` for machine-readable
output.

- **Documentation:** [docs.chainabit.com/en/cli](https://docs.chainabit.com/en/cli)
- **Command reference:** [docs.chainabit.com/en/cli/reference](https://docs.chainabit.com/en/cli/reference)
- **Installation guide:** [docs.chainabit.com/en/cli/installation](https://docs.chainabit.com/en/cli/installation)
- **Local tools, trust and permissions:** [docs.chainabit.com/en/cli/permissions](https://docs.chainabit.com/en/cli/permissions)

## What you can do

- **Talk to Chao in your terminal.** The interactive shell streams the answer, shows
  each tool call as it runs, and keeps the conversation on this computer so you can
  resume it later (`chainabit resume --last`).
- **Let Chao work in your folders, safely.** Local tools read, write and run programs
  only in folders you trust (`/trust` or `chainabit trust`), inside the operating
  system's sandbox, and ask before they change a file or run a program. Choose how
  much is asked with the permission modes (`/permissions`, Shift+Tab to cycle).
- **Manage your work.** List and update Bits, chains, long-term objectives, the
  agenda and kanban boards, and search everything in a workspace.
- **Automate.** Run any command from CI with a scoped API key and `--json`.
- **Connect your tools.** Install connectors and set up MCP tool connections.

<p align="center">
  <img src="https://raw.githubusercontent.com/Chainabit/cli/main/public/chainabit-commands.gif" alt="chainabit workspace list, chainy list and bits list in a terminal" width="720">
</p>

## Installation

Requires Node.js ≥ 20.

### Windows 10 and 11 (recommended: no admin, no PATH editing)

Open Windows PowerShell and run:

```powershell
irm https://raw.githubusercontent.com/Chainabit/cli/main/install.ps1 | iex
```

It installs for your user only, adds one folder to your user `Path`, and checks
itself with `chainabit --version`. Then open a **new** terminal window (an
already open window keeps the old `Path`) and run `chainabit --version`.

- It needs Node.js 20 or newer (`winget install OpenJS.NodeJS.LTS`, or
  <https://nodejs.org>). It stops with a clear message if Node.js is missing or
  too old.
- It uses `.cmd` launchers, so PowerShell's execution policy (`Restricted` is
  the Windows 10 default) cannot block `chainabit`.
- Specific version: `& ([scriptblock]::Create((irm https://raw.githubusercontent.com/Chainabit/cli/main/install.ps1))) -Version 2.3.0`
- Remove it again: `& ([scriptblock]::Create((irm https://raw.githubusercontent.com/Chainabit/cli/main/install.ps1))) -Uninstall`
  (your login in `~\.chainabit` is kept).
- Running a downloaded `install.ps1` file under the `Restricted` policy is
  refused by PowerShell itself; use the one-liner above, or
  `powershell -ExecutionPolicy Bypass -File .\install.ps1`.
- Windows 8.1 and older cannot run Node.js 20 and are not supported.

Something not working? `chainabit doctor` prints an "Install check" line that
says exactly what to do.

### macOS and Linux (recommended: no sudo)

Open a terminal as your normal user and run:

```bash
curl -fsSL https://raw.githubusercontent.com/Chainabit/cli/main/install.sh | sh
```

It installs for your user only, writes two launchers (`chainabit` and `cb`) into
`~/.local/bin`, and checks itself with `chainabit --version`. It never uses sudo and
never touches `~/.chainabit` (your login).

- It needs Node.js 20 or newer. It stops with a clear message if Node.js is missing or too old.
- It refuses to run as root: root-owned files would stop your own account from running or updating the CLI.
- It makes new terminals run this install first. When `~/.local/bin` is not on your `PATH`, or another
  `chainabit` earlier on your `PATH` would run instead (it says which file, and whether that one even
  starts), it adds one marked block to your shell startup file (`~/.profile`, `~/.bashrc` or `~/.zshrc`)
  that puts `~/.local/bin` first. Open a new terminal afterwards. `--no-modify-path` skips this and prints
  the line instead; `--uninstall` removes the block again.
- The launchers use the Node.js on your `PATH` when it is 20 or newer, and otherwise the Node.js the
  installer ran with.
- Specific version: `curl -fsSL https://raw.githubusercontent.com/Chainabit/cli/main/install.sh | sh -s -- --version 2.4.8`
- Remove it again: `curl -fsSL https://raw.githubusercontent.com/Chainabit/cli/main/install.sh | sh -s -- --uninstall`
  (your login in `~/.chainabit` is kept).

### Any system with npm already set up

```bash
npm install -g @chainabit/cli
```

On Linux this needs write access to npm's global folder (`npm prefix -g`); if npm answers `EACCES`, use the
installer above instead of `sudo`.

On Windows, if PowerShell says `chainabit` is not recognized, the npm global
folder (`npm prefix -g`) is not on your `Path`, or you opened the window before
installing. Use the Windows installer above instead.

## Quick start

```bash
# Log in
chainabit auth login

# Pin your workspace
chainabit workspace use <workspace-id>

# Open the AI shell
chainabit

# Or send a one-shot message
chainabit chao --message "Summarize my progress this week"
```

## Command groups

| Group | Description |
| --- | --- |
| `auth` | Sign in and out, device approvals, API keys |
| `workspace` | Pin and manage the workspace context |
| `account`, `invitation` | Account access, members and invitations |
| `wallet`, `billing`, `referrals`, `rewards` | Credits, billing and referrals |
| `search <query>` | Search sessions, storage, tasks, projects, chains, agents, memories, the calendar and attachments |
| `bit` / `bits` | Bits, the executable atomic tasks |
| `chain` | Executable workflows |
| `chainy` | Long-term objectives and progress |
| `agenda`, `kanban` | Your Bit agenda and kanban boards |
| `work` | Send tasks to your own computers and follow them |
| `file`, `share`, `memory`, `artifact` | Workspace files, share links, cloud memories and artifacts |
| `ai`, `chao` | Chat with Chao inline or streaming |
| `code <instruction>` | Local coding assistant for your working directory |
| `sessions`, `resume` | Local conversation history |
| `trust [folder]` | Trust a folder so local tools may work in it, or stop trusting it |
| `doctor` | Inspect local execution isolation and security posture |
| `connectors`, `mcp` | Connectors and MCP tool connections |
| `skills`, `plugins`, `agents` | Skills, plugins and agents, in the cloud and on this computer |
| `approvals`, `notifications`, `status` | Pending approvals, notifications and service status |
| `contribution`, `twin` | Contribution activity and your personal Twin |
| `config` | Account rules for the CLI |
| `update` | Check for and install the latest CLI version |

Add `--help` to any command or subcommand for detailed usage and examples, or see
the full [command reference](https://docs.chainabit.com/en/cli/reference).

## The interactive shell

`chainabit` with no command opens the shell. Type a message, or:

| Input | What it does |
| --- | --- |
| `/` | Opens the command palette (`/help` lists every command) |
| `/trust` | Trust this folder so local tools may work here |
| `/permissions` | Permission modes and local tool rules |
| `/model`, `/config` | Choose the model; settings, usage and profile |
| `!<command>` | Runs a command in your own shell |
| Shift+Tab | Cycles the permission mode |
| Esc / Ctrl+C | Stops a running command or cancels the reply (see below) |

## Global flags

| Flag                | Description                                          |
| ------------------- | ---------------------------------------------------- |
| `--json`            | Machine-readable output (respected by every command) |
| `--api-url <url>`   | Override the API endpoint for this invocation        |
| `--env-file <path>` | Load env vars from a file                            |

## Creating an automation key

Create the key from your signed-in human session before configuring CI:

```bash
chainabit auth keys create "github-actions" --ttl 90 --scope execution:run
```

When the server requires identity verification, the CLI asks for your account
password without displaying it and completes any required authenticator step.
It retries the same key request once after verification. Cancelling or providing
incorrect verification evidence creates no key.

JSON mode never prompts. Explicit verification input can be supplied with
`--password-env`, `--password-file`, or `--password-stdin`, and `--totp-env` when
an authenticator is required. Use the issued scoped key from your CI secret store
for unattended jobs. The key is displayed only once when it is created.

## Configuration

The CLI stores credentials in `~/.chainabit/config.json` after login. You can also supply
environment variables directly or via a file:

```bash
# Load from a file for this command only
chainabit --env-file .env.local chain list

# Or export for the whole shell session
export CHAINABIT_BASE_URL=https://api.chainabit.com/api/v1
export CHAINABIT_TOKEN=cbt_live_...
chainabit chain list
```

See [`.env.example`](./.env.example) for all supported variables.

## Local conversations

Chats started with `chainabit chao`, the interactive shell, and `chainabit code`
keep their history on this computer. Chainabit still requires authenticated API
access for inference, tools, models, and usage enforcement.

```bash
chainabit chao --message "Explain this project"
chainabit sessions list
chainabit resume <conversation-id>
chainabit resume --last
chainabit chao --session <conversation-id> --message "Continue"
chainabit sessions show <conversation-id>
```

History is scoped to the API endpoint, account, workspace, and project directory.
Switching accounts or workspaces selects separate local history. Logging out
preserves local history; sending a message requires current authorization. Saved
history can be reviewed offline after its scope has been established online.

Closing the CLI preserves the current conversation. `/retry` reconnects the last
execution using its original identity. Sending another message first reconciles
an interrupted turn. While a command is running on your computer, one Esc or
Ctrl+C stops that command (its whole process tree) and the turn goes on, with
what the command printed so far as its result; a second press within one and a
half seconds cancels the turn. With no command running, the first Ctrl+C
requests cancellation and a second Ctrl+C exits. A command on your computer has
no time limit: only your stop ends it, never a lost connection. A result that
cannot be delivered because the connection is down is kept on disk and delivered
when it is back, also after a restart. A closed connection may leave server work running, so
reconnect before retrying to reconcile the server execution state.

History stays until you delete it:

```bash
chainabit sessions delete <conversation-id>
chainabit sessions prune --before 2026-01-01
chainabit sessions prune --before 2026-01-01 --apply
chainabit sessions reset --yes
```

Pruning previews changes unless `--apply` is supplied. Reset deletes settled
conversations in the current scope. Unresolved executions and unreadable files
are preserved for recovery.

Default storage locations are `~/Library/Application Support/Chainabit/cli` on
macOS, `%LOCALAPPDATA%\\Chainabit\\cli` on Windows, and
`$XDG_DATA_HOME/chainabit/cli` (or `~/.local/share/chainabit/cli`) on Linux.
`CHAINABIT_DATA_DIR` selects an alternative local data directory. Credential
storage is separate from chat files.

`chainabit ai sessions` continues to manage cloud conversations. Importing an
existing cloud conversation is explicit:

```bash
chainabit sessions import <cloud-session-id>
```

Local chat requires an API version supporting local conversation executions.
An older API produces an upgrade error; it does not silently create a cloud chat.

## Contributing

The CLI source is private, so this repository accepts documentation and metadata pull requests only. Read [CONTRIBUTING.md](CONTRIBUTING.md) for the workflow and [SECURITY.md](SECURITY.md) to report a vulnerability.

## License

Use of the CLI is subject to the Chainabit [Terms of Use](https://chainabit.com/policies/terms) and [Privacy Policy](https://chainabit.com/policies/privacy).
