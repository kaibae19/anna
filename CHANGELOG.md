# Changelog

What changed in the scaffold, newest first, in plain words. Anna has no version numbers past v0.1 yet, so entries go by
the date the change landed on `main`. After a `git pull`, rerun `./install.sh`
(the docs' guide "Update after git pull" has the details).

## 2026-12-18

- **What the glue is.** A new reference page, The harness, lists every Claude Code feature Anna depends on (hook
  events and their answers, subagents, skills, headless runs, settings, channels, transcripts, the always-on session),
  what each is for, and what a port to another harness like Codex or OpenCode would need, in a suggested order.

## 2026-12-16

- **A tighter rule for unattended runs.** The headless settings allowed `TZ=* date*`; the `*` also matches spaces, so the
  rule was wider than "show the date". It now names your own timezone exactly. Rerun `./install.sh` to get it.
- **The fact check sees the end of long output.** It kept only the first 1,200 characters of each tool result, so the
  newest lines of a log were cut off. It now keeps the start and the end.
- **First local-model results** on the site and in the roadmap: close at sorting context, not good enough for the action gate.

## 2026-12-02

- **A changelog.** This file, also on the docs site as the Changelog page. Every change adds its line here.
- The changelog no longer names the site's custom domain (it's set in the Pages settings, not in the repo).
- **The nightly close no longer gets stuck on running background work.** If the working session still had a background
  task when `anna-day close` typed `/exit`, Claude Code asked "Background work is running" and waited for a key. The
  close gave up, and the morning retry then exited without the stop marker, so `anna-brain` resumed yesterday's session
  and no new one started. `anna-day` now takes the default, **Exit and stop tasks**, and names the stopped tasks in the
  stream (`close: /exit stopped background work: …`).

## 2026-12-01

- **Piles that drain.** A proposal raised twice without an answer is dropped by the nightly ingest (it can be reopened);
  the one seen most often is raised first; old clock notes lapse instead of staying due forever.
- **The gate stamps its own time.** `anna-gate-hook` writes the real time on the gate's `now:` line for every caller,
  headless runs included. The bot returns before the stamp (it has no engines).

## 2026-11-30

- **Login check.** Anna tells you before the Claude login expires.
- **Optional fact check on replies.** With `engines.epistemic_stop = "block"`, the epistemic engine checks a reply after
  it's shown and asks for one short follow-up when a claim needs rechecking.

## 2026-11-28

- **Tell reaches you once.** A message sent through `anna-tell` is said once, not again by a second path.

## 2026-11-15

- The gate's `now:` line carries the real time.

## 2026-11-13 – 2026-11-14

- **Example pushed senses:** Prometheus alerts and a container-update digest.
- Site: "fast side / slow side" throughout; the engine map's questions wrap inside their boxes.

## 2026-11-12

- **Fast and slow: one Anna, two modes.** The Telegram bot is her fast side, the working session her slow side.
- **How Anna tells you things:** one door for everything (`anna-tell`), routed to where you are and held during your quiet hours.

## 2026-11-09

- **Contracts v1 and the proposals loop.** Nightly runs propose changes; you accept, decline or put them off.
- **Gate:** says exactly what it enforces and catches more; a known list everywhere, and what it doesn't catch.

## 2026-11-08

- **Senses ship:** `anna-senses` takes pushed senses over HTTP and a drop folder (MQTT optional).
- **Engines that run themselves, her own journal and a nightly dream.**
- **Record access log** (`anna-access`) and a bot reply guard (a Telegram turn can't end without a reply).
- **Update path:** an existing record gets new template files, never overwritten, never re-adding one you removed.
- Guided first start; CI runs every test suite on each push and pull request; the leak check covers every tracked file.
- Fixes from a walk on a clean machine: the bot, the relay, `install.sh`.

## 2026-11-07

- **The site:** a front page with the docs under `/docs/` (GitHub Pages), SEO and link previews.
- **A record that grows:** portable concepts, a configurable folder of things (`record.things`), names that last.
- Docs: how Anna is built, her record, senses.

## 2026-11-06

- A short README front door; a host template with front matter so merlin's `host_history` works; docs for adding merlin.

## 2026-11-05

- **Docs site:** getting started, guides and reference (MkDocs).
- A read-through of every part (bin, hooks, skills, agents, bot, record template, tests) with the fixes it found;
  `tests/run-all` runs every suite.
- The brain is not the agent: identity is grown, not installed.

## 2026-11-01

- **Engines as subagents:** six engines, and the action gate enforced by `anna-gate-hook`.
- Philosophy docs rewritten for the scaffold; headless runs can't reset, force-push or clean through `git -C`.

## 2026-10-31

- **Anna v0.1:** a scaffold for a personal agent.
- `anna-day` clears the input line before typing a command, and clears the stop marker when `/exit` doesn't take.
