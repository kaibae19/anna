---
description: "Exactly what Anna uses Claude Code for: every hook event, CLI flag, settings key and file location the glue depends on, and what a port to another harness (Codex, OpenCode, …) would have to replace."
---

# The harness: what the glue is

Anna runs on [Claude Code](https://code.claude.com/), but most of her isn't Claude Code. The
[philosophy](../concepts/philosophy/README.md#portable-core-thin-glue) says the glue is thin, so a port to another
harness rewrites glue, not Anna. This page turns that sentence into a list: every Claude Code feature the scaffold
leans on, where, for what, and what a port would need in its place. It's for anyone thinking about running Anna on
Codex, OpenCode, Aider, their own loop, or a local model.

!!! tip "New to this?"
    A **harness** is the program around a language model that turns it into an agent: it reads your prompt, gives the
    model tools (run a command, edit a file), runs them, keeps the conversation, and fires events along the way. Claude
    Code is one; Codex CLI and OpenCode are others. **Glue** is the part of Anna that only exists because of the
    harness: the settings files, the hook wiring, the flags on a command line.

**Status:** no port has been done. This list comes from reading the scaffold's own code (`hooks/settings.hooks.json`,
`bin/`, `config/`, `bot/`), not from a port attempt, so expect a port to find one or two things missing here.

## What isn't glue

These are plain files and programs. Any harness that can read files and run commands can use them unchanged.

| Part | Where | Why it ports |
|---|---|---|
| The record | your record repo | Markdown in git. |
| Memory search | [merlin](../guides/merlin.md) | An MCP server: MCP is an open protocol that other harnesses speak too. |
| Most scripts | `bin/` | Bash and Python. They read stdin, print text, write files. Eight touch Claude Code and are covered below: `anna-brain`, `anna-day`, `anna-engine`, `anna-run`, `anna-tg`, `anna-stream` (transcripts), `anna-relay` (the fakechat port) and `anna-checks` (`claude auth status --json` for the login check). |
| The engines' and skills' instructions | `agents/*.md`, `skills/*/SKILL.md` | The bodies are prompts as text. Only the frontmatter is Claude Code's. |
| The shapes engines answer in | `contracts/v1.json` | Checked by [`anna-contract`](commands.md#anna-contract), not by the harness. |
| Timers | `systemd/` | systemd runs the schedule; the harness only gets called. |
| Configuration | `anna.toml` | Read by Anna's scripts, not by Claude Code. |

## The glue, feature by feature

### 1. Hooks: the biggest piece

Most of Anna's habits are hooks, so they happen whether or not the model remembers them ([hooks](hooks.md) has the
detail). A port needs the same **events**, the same **input on stdin**, and the same **three kinds of answer**.

| Claude Code event | Anna's command | What it's for | A port needs |
|---|---|---|---|
| `SessionStart` (`startup`, `resume`) | `anna-session-start` | What happened while no one was looking; Lately | Text injected at session start |
| `UserPromptSubmit` | `anna-stream hook`, `anna-tell hook-prompt` | Log her words; add the stream, the interpretation and unanswered tells as context | A hook before each turn that can add context |
| `PreToolUse` on `Bash`, `mcp__.*`, `Agent` | `anna-gate-hook` | The action gate: deny a state change without a recent `go` | A pre-tool hook that can **deny** with a reason |
| `PreToolUse` on the relay's reply tool | `anna-epistemic-hook` | Fact check a reply going back to the bot | Same, on one tool |
| `PostToolUse` on reads, edits, Bash, merlin | `anna-access hook` | The access log | A post-tool hook (or the harness's own log) |
| `Stop` | `anna-stream hook` | Log her reply | Something that fires when a turn ends, with the reply text |
| `Stop` | `anna-epistemic-hook`, `anna-bot-reply-guard` | Fact check; bot reply guard | A turn-end hook that can **send the model back** with a reason |
| `Notification` (`idle_prompt`) | `anna-idle-checkpoint`, `anna-tell hook-idle` | Idle checkpoint; tell what's waiting | An idle event, or a timer that checks the session |
| `SessionEnd` | `anna-session-draft` | Draft the journal material | An end-of-session event (the nightly fold catches misses) |

What the hooks read from stdin: `session_id`, `transcript_path`, `prompt`, `tool_name` and `tool_input`,
`last_assistant_message`. What they answer, as JSON on stdout:

- **Add context:** `{"hookSpecificOutput": {"hookEventName": "UserPromptSubmit", "additionalContext": "…"}}`.
- **Deny a tool call:** `{"hookSpecificOutput": {"hookEventName": "PreToolUse", "permissionDecision": "deny", "permissionDecisionReason": "…"}}`.
- **Don't end the turn yet:** `{"decision": "block", "reason": "…"}` from `Stop`; the model reads the reason and goes on.

The last two are the ones that matter most. Without a pre-tool deny the gate is advice instead of a lock; without a
turn-end block the fact check can only log, not correct.

### 2. Subagents: the engines

The six engines are Claude Code subagents: `agents/anna-*.md`, installed to `~/.claude/agents/`. Claude Code reads the
frontmatter (`tools`, `model`, `omitClaudeMd`, `maxTurns`); the body is the prompt. They run two ways:

- **Called by the working session** with the Agent tool (the action gate, memory, goals, curiosity).
- **Run by a hook**, headless: `anna-engine` calls `claude -p --agent anna-NAME --tools "" --strict-mcp-config` with the
  input on stdin and reads the fenced block from stdout (interpretation, epistemic).

A port needs: one prompt, one chosen model, no tools (memory: read-only tools), text in, text out, a timeout. That's
the easiest part to replace: a few lines against any model API would do.

### 3. Skills: the session procedures

`skills/anna-*/SKILL.md` (morning, wrap-up, checkpoint, evening fold, dream, setup, proposals) are Claude Code skills,
started as slash commands: by you in a session, and by the timers as `claude -p "/anna-morning"`. A port needs a way
to start a run with a stored prompt file. The text is the procedure; nothing in it depends on the harness except the
tool names it mentions.

### 4. Headless runs

`anna-run` and `anna-engine` use Claude Code's print mode:

- `claude -p PROMPT --settings FILE --output-format text`: one run, no conversation kept, output on stdout.
- `CLAUDE_CODE_OAUTH_TOKEN` (from `claude setup-token`) so a timer can run without a login.

A port needs a non-interactive mode with its own settings file.

### 5. Permissions: deny by default

Each kind of session gets its own settings file, filled in by `install.sh`:

| File | For | What it uses |
|---|---|---|
| `config/headless-settings.json.in` | timers | `permissions.defaultMode: "dontAsk"`, an `allow` list of exact commands (`Bash(git -C … *)`), `Read`/`Edit` path rules |
| `bot/settings.json.in` | the bot | the same, plus `enabledPlugins`, `disableClaudeAiConnectors`, `additionalDirectories` |
| your `~/.claude/settings.json` | every session | the hooks |
| `--dangerously-skip-permissions` | the working session | no prompts; the gate hook holds the line instead ([security](../concepts/security.md)) |

A port needs per-command allow rules (or a sandbox that does the same) and a mode where anything unlisted is refused
without asking, since nobody is there to answer at 04:00.

### 6. Channels: the relay and the bot

This is the most Claude Code-specific piece. **Channels** push a message into a running, idle session as if someone
typed it ([the relay](../concepts/relay.md)):

- The bot: `claude --channels plugin:telegram@claude-plugins-official plugin:fakechat@… --model … --settings … --append-system-prompt …`.
- The working session: `--channels plugin:fakechat@claude-plugins-official`; the relay posts to its local port, and
  Anna answers with the channel's `reply` tool.

A port needs some way to put a message into a live session from outside. Without it the bot and the working session
can still share the record and the stream, but a hand-off waits until you next type something, or a timer starts a
headless run to take it.

### 7. Instructions loaded every session

`config/home-CLAUDE.md.in` becomes `~/CLAUDE.md`, which Claude Code loads in every session started in your home folder.
The memory index comes along through Claude Code's auto memory: `install.sh` symlinks
`~/.claude/projects/<home folder, dashed>/memory` to the record's `memory/`, and Claude Code loads its `MEMORY.md`. So
every session starts with the house rules and the index. A port needs its own always-loaded instructions file (many harnesses read
an `AGENTS.md` or a system-prompt file), plus `--append-system-prompt`'s equivalent for the bot's prompt.

### 8. The always-on working session

`anna-brain` and `anna-day` keep one interactive session open all day:

- `claude --dangerously-skip-permissions -n NAME --session-id ID` to start, `--resume ID` to come back to the same
  conversation after a crash or the nightly close.
- `--model` from `models.brain`; with the relay on, `--settings ~/.claude/anna-brain-settings.json` and the fakechat channel.
- `--remote-control` (optional, `day.remote_control`) so you can reach the session from your phone.
- `anna-day` drives the terminal with `screen -X stuff` (types `/exit`, `/remote-control`, answers the folder-trust
  question) and reads it with `screen -X hardcopy`, looking for Claude Code's own on-screen words
  (`bypass permissions on`, `remote-control is active`, the background-work dialog).

That last part is glue at its thinnest and most fragile: it depends on Claude Code's screen text, so it changes when
Claude Code's wording does. A port would replace it with whatever the other harness offers for starting, resuming and
stopping a session from a script.

### 9. Session transcripts

A few scripts read Claude Code's transcript files directly:

- **Where:** `~/.claude/projects/<working folder with every non-alphanumeric character turned into ->/<session id>.jsonl`.
- **What they read:** timestamped lines, the last assistant message (when the `Stop` input doesn't carry it yet), the
  tool calls and their output (the session drafts the journal is written from).
- **One trap:** Claude Code appends untimestamped lines while a session sits idle, so `anna-day` measures quiet time from
  the last `timestamp` inside the file, not from the file's modification time.

A port needs the other harness's transcript (or its own log) in a form a script can read, and a small reader for it in
`anna-session-draft`, `anna-stream` and `anna-day`.

### 10. Login

`anna-checks` reads `claude auth status --json` to warn before the login expires, and headless runs can use a
`claude setup-token` token. A port needs the other harness's way to tell whether it's logged in.

### 11. MCP and plugins

merlin is an MCP server, so it should work from any harness that speaks MCP (not yet tried from one). The Telegram bot and the relay are Claude Code **plugins** from the official plugin
marketplace (`telegram@claude-plugins-official`, `fakechat@claude-plugins-official`). Tool names follow Claude Code's
pattern (`mcp__merlin__search`, `mcp__plugin_fakechat_fakechat__reply`), and the settings files, the gate and the
skills mention those names, so a port renames them in those places.

## A port, in order

If you want to try one, this order gets a useful Anna soonest:

1. **The record, merlin and the scripts.** Nothing to do: they run as they are.
2. **Instructions loaded every session** (7) and **headless runs with deny-by-default settings** (4, 5). With these the
   morning, evening, dream and wrap-up runs work, so the record keeps growing.
3. **The engines** (2) as plain model calls.
4. **Hooks** (1), in this order: context before each turn, pre-tool deny (the gate), turn-end block (the fact check),
   session start, session end, idle.
5. **Transcripts** (9) for the session drafts.
6. **The always-on session and the relay** (6, 8). The relay is optional in the scaffold (`relay.enabled`), so without it
   the bot and the working session still share the record and the stream; hand-offs just wait.

## When this page goes stale

When a hook, flag or settings key is added to the scaffold, add it here in the same change. `hooks/settings.hooks.json`
and `grep -rn 'claude ' bin/ bot/` are where to look.
