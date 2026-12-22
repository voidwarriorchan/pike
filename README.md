# pike

A coding agent for the terminal: [Pi](https://github.com/earendil-works/pi)
with a set of extensions built in, as one executable. Install it, run `pike`,
log in to a model provider. Nothing else is installed first: no Node, no
packages, no settings file.

pike is Pi under another name, not a fork, and is not affiliated with Pi's
authors. This repository holds its releases, its installer and this README;
the extensions' source is not published.

## Install

With Homebrew, on macOS or Linux:

```sh
brew install voidwarriorchan/tap/pike
```

The full name matters. Homebrew's own `pike` is the Pike programming
language, an unrelated tool whose command has the same name.

Or with the installer script:

```sh
curl -fsSL https://github.com/voidwarriorchan/pike/releases/latest/download/install.sh | sh
```

On Windows, with Scoop:

```powershell
scoop bucket add voidwarriorchan https://github.com/voidwarriorchan/scoop-bucket
scoop install voidwarriorchan/pike
```

Or with the PowerShell installer:

```powershell
powershell -c "irm https://github.com/voidwarriorchan/pike/releases/latest/download/install.ps1 | iex"
```

The installer scripts download the archive for your machine, check it
against the release's `SHA256SUMS`, and install it under
`~/.local/share/pike/versions/` with `~/.local/bin/pike` linked to it. Scoop
installs it under `%USERPROFILE%\scoop\apps\pike\current`; the PowerShell
installer installs it under `%LOCALAPPDATA%\pike\versions\` and writes
`%LOCALAPPDATA%\pike\bin\pike.cmd`, which you add to `PATH`.
`PIKE_INSTALL_DIR` and `PIKE_BIN_DIR` move the two installer locations on
either platform.

There are builds for macOS, Linux and Windows, each on arm64 and x64. Linux
needs glibc, so Alpine is not supported. Windows builds need Windows 10 or
later; the PowerShell installer needs version 1803 or later, whose `tar.exe`
unpacks the archive, while Scoop brings its own extractor.

## Check an installation

Run `pike doctor` or `pike doctor --json`. Both check the installed versions,
who updates this copy, whether the agent's settings parse, and the optional
Claude bridge's registration and dependencies. They don't start a session,
contact a provider, download anything, refresh the bridge or change files.
A bridge you chose not to install is healthy. Use `--agent-dir <dir>` to
check a different agent directory. No account contents or personal paths
are printed. Exit codes: 0 healthy, 1 problems found, 2 usage error.

## Update and uninstall

| Installed with | Update | Uninstall |
| --- | --- | --- |
| Homebrew | `brew upgrade voidwarriorchan/tap/pike` | `brew uninstall voidwarriorchan/tap/pike` |
| Scoop | `scoop update pike` | `scoop uninstall pike` |
| The installer script | `pike update` | delete `~/.local/share/pike` and `~/.local/bin/pike` |
| The Windows installer | `pike update` | delete `%LOCALAPPDATA%\pike` and the `%LOCALAPPDATA%\pike\bin` entry in `PATH` |

`pike update` runs the installer from the latest release. It keeps the
version it replaces, which a session still running reads its themes from, and
removes older ones. On a Homebrew or Scoop installation it changes nothing
and names the package manager's command instead.

For **script installations only**, `pike update --rollback` switches the link
or Windows launcher back to the previous version recorded by the installer.
It works offline, leaves both releases in place and does not touch settings,
sessions or the installed bridge. Start a new session to use the restored
version. A first installation, or one without a rollback record, has no such
target. Use the same `PIKE_INSTALL_DIR`, `PIKE_BIN_DIR` and agent directory as
for the upgrade. A changed executable, mismatched launcher or incompatible
bridge dependencies cause a refusal, not an automatic repair. Use Homebrew
or Scoop to manage versions they installed.

Your settings, logins and sessions are in `~/.pike` (`%USERPROFILE%\.pike` on
Windows), which none of these uninstalls removes.

## First run

Run `pike` in a project. With no credentials it says so and waits: `/login`
signs in to a provider, or start it with a provider's API key in the
environment. `docs/providers.md` beside the executable lists the providers.

These extensions are built in. The ones that cost requests or start background
processes (cua-driver, hands, suggest, translate) stay off until you switch
them on:

| Extension | What it adds | Before it does anything |
| --- | --- | --- |
| footer, quota | Working tree, model and quota in the footer; `~` marks stale readings. `/quota` shows resets and `/footer stats` shows branch usage | Nothing |
| antigravity | Google’s own agent and tools through the official CLI, with independent 5-hour and weekly quota | Install `agy`, run `agy login`, then `/antigravity status` |
| gemini-auto | Sticky Gemini routing: prefer Antigravity, then fall back to Google AI Ultra before work begins | Run `/gemini-auto login`, then choose `gemini-auto/gemini-4-neon` in `/model` |
| google-ai-ultra | Multiple Google AI Ultra plan accounts (`google-ai-ultra-<id>`) and automatic routing; `/google-ai-ultra status` explains the last placement | `/google-ai-ultra add <id>`, then `/login google-ai-ultra-<id>` |
| input-limits | Recovers from oversized requests; `/input-limits` reports reductions and recovery history | Nothing |
| choose | Choice lists the model can put to you (`choose` tool) | Nothing |
| cua-driver | Background desktop and browser automation through [Cua Driver](https://cua.ai/cua-driver); `/cua-driver status` checks daemon and macOS TCC grants | Install `cua-driver`, grant permissions on macOS, then `/cua-driver on` |
| session-recall | The model can filter, search and read individual branches of past sessions | Nothing |
| hands | Background tasks with explicit patch staging; `/hands inspect <id>` shows reports and usage | `/hands on`, then `/hands-models` once, to choose the models tasks may use |
| exa | Exa search with domain/date filters and highlights; balanced excerpts for large batches | `/exa` once, to save an Exa API key |
| openai-fast | Priority requests; `/fast status` shows the requested and reported service tiers | `/fast on`, per session |
| suggest | The next prompt, predicted and drawn as ghost text; Tab fills it in | `/suggest on` |
| translate | Japanese prompts rewritten into English for the model, and its answers shown in Japanese | `/translate on` |

`pike config` lists the built-in extensions and turns any of them off; so does
`"extensions": ["-builtin:translate"]` in `~/.pike/agent/settings.json`.

## Claude subscriptions

One extension is not built in. `claude-bridge` offers the models of a Claude
subscription, as `claude-personal`, through Claude Code's login. It works
through Anthropic's Claude Agent SDK, which nobody else may redistribute, so
pike ships the bridge and your machine fetches the SDK:

```sh
pike claude-bridge
```

This downloads the SDK from npm into `~/.pike/agent/claude-bridge`, a few
hundred megabytes because Claude Code comes with it, and switches the bridge
on. It needs no Node or npm. Then start `pike` and choose a `claude-personal`
model; `/claude-login` signs in if Claude Code is not logged in on this
machine already. `/claude-status` shows observed availability and the last
routing decision without a new request. The SDK and your subscription are Anthropic's, under
Anthropic's terms, which the SDK's `LICENSE.md` points to.

After an upgrade pike keeps the bridge in step by itself. When a new version
needs a newer SDK it says so at startup, and the same command fetches it.
`pike claude-bridge remove` takes the bridge out again and keeps its settings,
`~/.pike/agent/claude-bridge.json`.

## Where things are

pike keeps to its own names, so it runs beside a Pi installation without
either seeing the other's settings, logins or sessions:

| Pi | pike |
| --- | --- |
| `pi` | `pike` |
| `~/.pi/agent/` | `~/.pike/agent/` (`%USERPROFILE%\.pike\agent\` on Windows) |
| `.pi/` in a project | `.pike/` |
| `PI_CODING_AGENT_DIR`, `PI_CODING_AGENT_SESSION_DIR` | `PIKE_CODING_AGENT_DIR`, `PIKE_CODING_AGENT_SESSION_DIR` |

Pi's own documentation is shipped beside the executable and says `pi` and
`~/.pi` throughout; read them as the names above. Everything else is Pi's:
`AGENTS.md`, sessions, themes, MCP servers, and packages, which
`pike install` installs as `pi install` does; an npm package needs `npm` on
your `PATH`, or the package manager the `npmCommand` setting names, as it
does for Pi's own binary.

## What differs from Pi

- `pike --version` prints the executable's version and Pi's. The
  `package.json` beside the executable carries Pi's version, because Pi sends
  it to pi.dev to be served a model catalog its code can read.
- Pi's check for a newer Pi is off, since it would name Pi's installer.
  `pike update` updates the executable; `pike update --extensions` and
  `pike update --models` are Pi's and unchanged.
- Hands forks its child workers by running the executable again, and keeps
  task state in `~/.pike/agent/hands.sqlite`.

## License

MIT; see `LICENSE`. `NOTICE.md` and, beside the executable,
`THIRD-PARTY-NOTICES.md` cover Pi, the Bun runtime and every bundled package.
