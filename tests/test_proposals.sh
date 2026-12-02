#!/bin/bash
# tests/test_proposals.sh — anna-proposals: ingest a handoff's "Proposed" items once, raise one a day, keep a status.
# A throwaway record and config. Run from the repo root: tests/test_proposals.sh
set -u
cd "$(dirname "$0")/.."
P=$PWD/bin/anna-proposals
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
# stub anna-stream first on PATH: the tool writes stream lines (drops), and a test must never reach the live stream
mkdir -p "$T/stub"; printf '#!/bin/sh\necho "$*" >> "%s/stream.log"\n' "$T" > "$T/stub/anna-stream"; chmod +x "$T/stub/anna-stream"
export PATH="$T/stub:$PATH"
export ANNA_CONFIG=$T/anna.toml ANNA_PROPOSALS=$T/self/proposals.md
printf '[anna]\nuser = "Sam"\ntimezone = "UTC"\n[paths]\nstate = "%s/state"\nrecord = "%s"\n' "$T" "$T" > "$ANNA_CONFIG"
fail=0
ok() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }
mkdir -p "$T/journal/handoffs"
cat > "$T/journal/handoffs/2026-01-01-dream.md" <<'EOF'
> Headless run, exit 0

## Dreamt
A night.

## Proposed for a reviewed session
1. **New memory lesson `record-first`:** search the record before calling something unknown.
   - 11-08 12:07: .60 "unidentified", but the runbook had it.
2. **`planning/backlog.md`:** add "the timer drifts".

## Could not
- **not a proposal:** this is in another section.
EOF
cat > "$T/journal/handoffs/2026-01-02-evening.md" <<'EOF'
Folded.

**Proposed for the next session**
- **memory:**
  - `a.md` front matter doesn't parse.
- **retrieval:** nothing to add.
- **still open:** p-PLACEHOLDER (record-first), seen again tonight.

**⚠ Odd**
- **not a proposal either**
EOF
out=$("$P" ingest "$T/journal/handoffs/2026-01-01-dream.md")
ok "ingest: two items from a ## section" 'grep -q "2 new" <<<"$out"'
ok "ingest: the next section is not read" '! grep -q "not a proposal" "$ANNA_PROPOSALS"'
ok "ingest: again adds nothing" '"$P" ingest "$T/journal/handoffs/2026-01-01-dream.md" | grep -q "0 new"'
id=$("$P" list | grep record-first | cut -d" " -f1)
sed -i "s/p-PLACEHOLDER/$id/" "$T/journal/handoffs/2026-01-02-evening.md"
out=$("$P" ingest "$T/journal/handoffs/2026-01-02-evening.md")
ok "ingest: bold-line section, one real item ('nothing to add' skipped, the id reference not a new item)" 'grep -q "1 new" <<<"$out"'
ok "ingest: the referenced proposal notes 'seen again'" '"$P" show "$id" | grep -q "seen again (evening 2026-01-02)"'
ok "ingest: a short heading line takes its first child as the summary" '"$P" list | grep -q "memory: \`a.md\` front matter"'
ok "list: a repeated one shows its count" '"$P" list | grep "$id" | grep -q "seen 1×"'
ok "list: three live" '[ "$("$P" list | grep -c "^p-")" = 3 ]'
nx=$("$P" next)
ok "next: oldest open first, as id<TAB>summary" '[ "${nx%%	*}" = "$id" ]'
ok "raised-in: a reply without a question doesn't count" '[ -z "$(echo "New memory lesson record-first: search the record." | "$P" raised-in -)" ]'
ok "raised-in: a reply that asks it marks it raised" 'echo "Last night I proposed a memory lesson: search the record first before calling something unknown. Want it?" | "$P" raised-in - | grep -q raised'
ok "next: nothing more today (one a day)" '[ -z "$("$P" next)" ]'
ok "set: accepted with her words" '"$P" set "$id" accepted --said "yes; do it" | grep -q accepted && "$P" show "$id" | grep -q "said \"yes, do it\""'
ok "set: unknown status refused" '! "$P" set "$id" maybe 2>/dev/null'
ok "set: unknown id refused" '! "$P" set p-000000 applied 2>/dev/null'
"$P" set "$id" applied --commit abc1234 >/dev/null
ok "list: applied drops out of the default list" '! "$P" list | grep -q "$id" && "$P" list --all | grep -q "$id"'
# later comes back after 7 days, raised twice stops: fake the history dates
id2=$("$P" list | grep timer | cut -d" " -f1)
"$P" set "$id2" later >/dev/null
sed -i "s/^- history: \(.*\)$(date -u +%F) later/- history: \12000-01-01 later/" "$ANNA_PROPOSALS"
sed -i "s/$(date -u +%F) raised/2000-01-01 raised/" "$ANNA_PROPOSALS"
ok "next: 'later' comes back after 7 days" '"$P" next | grep -q "$id2"'
"$P" set "$id2" raised >/dev/null; sed -i "s/$(date -u +%F) raised/2000-01-02 raised/" "$ANNA_PROPOSALS"
"$P" set "$id2" raised >/dev/null; sed -i "s/$(date -u +%F) raised/2000-01-03 raised/" "$ANNA_PROPOSALS"
ok "next: raised twice without an answer isn't raised again" '! ANNA_PROPOSALS_EXPIRE_FROM=2099-01-01 "$P" next | grep -q "$id2"'
ok "list: but stays in the list" '"$P" list | grep -q "$id2"'
ok "expire: raises before ANNA_PROPOSALS_EXPIRE_FROM are left alone (an existing pile)" '"$P" show "$id2" | grep -q "^## $id2 · raised"'
ok "expire: next itself drops nothing (it only reads)" '[ -z "$("$P" next 2>&1 | grep dropped)" ] && "$P" show "$id2" | grep -q "^## $id2 · raised"'
: > "$T/journal/handoffs/2026-01-09-evening.md"
ok "expire: by default, the nightly ingest marks it dropped (no answer)" '"$P" ingest "$T/journal/handoffs/2026-01-09-evening.md" | grep -q "1 dropped (no answer)" && "$P" show "$id2" | grep -q "^## $id2 · dropped" && "$P" show "$id2" | grep -q "no answer after 2 raises"'
ok "dropped: the drop went to the (stubbed) stream" 'grep -q "dropped (no answer" "$T/stream.log"'
ok "dropped: lists today's drop" '"$P" dropped | grep -q "$id2"'
ok "a bad ANNA_PROPOSALS_EXPIRE_FROM doesn't break the tool" 'ANNA_PROPOSALS_EXPIRE_FROM=2026-13-45 "$P" list >/dev/null 2>&1'
ok "expire: dropped leaves the default list, stays in --all" '! "$P" list | grep -q "$id2" && "$P" list --all | grep -q "$id2"'
ok "expire: reopen works" '"$P" set "$id2" open | grep -q open'
# repeat count orders the queue: a fresh file, two open, the second seen twice → raised first
export ANNA_PROPOSALS=$T/p2.md
cat > "$T/journal/handoffs/2026-02-01-dream.md" <<'EOT'
## Proposed for a reviewed session
1. **first idea:** alpha bravo charlie delta.
2. **second idea:** echo foxtrot golf hotel.
EOT
"$P" ingest "$T/journal/handoffs/2026-02-01-dream.md" >/dev/null
a=$("$P" list | grep alpha | cut -d" " -f1); b=$("$P" list | grep echo | cut -d" " -f1)
ok "next: without repeats, file order" '[ "$("$P" next | cut -f1)" = "$a" ]'
printf '## Proposed for a reviewed session\n- **still open:** %s, again.\n' "$b" > "$T/journal/handoffs/2026-02-02-dream.md"
printf '## Proposed for a reviewed session\n- **still open:** %s, and again.\n' "$b" > "$T/journal/handoffs/2026-02-03-dream.md"
"$P" ingest "$T/journal/handoffs/2026-02-02-dream.md" "$T/journal/handoffs/2026-02-03-dream.md" >/dev/null
ok "next: the most-repeated due one is raised first" '[ "$("$P" next | cut -f1)" = "$b" ]'
ok "list: shows seen 2×" '"$P" list | grep "$b" | grep -q "seen 2×"'
# a repeat of a raised proposal isn't a raise
export ANNA_PROPOSALS=$T/p3.md
printf '## Proposed for a reviewed session\n1. **third idea:** india juliet kilo lima.\n' > "$T/journal/handoffs/2026-03-01-dream.md"
"$P" ingest "$T/journal/handoffs/2026-03-01-dream.md" >/dev/null
c=$("$P" list | grep india | cut -d" " -f1)
"$P" set "$c" raised >/dev/null; sed -i "s/$(date -u +%F) raised/2000-01-01 raised/;s/$(date +%F) raised/2000-01-01 raised/" "$ANNA_PROPOSALS"
printf '## Proposed for a reviewed session\n- **still open:** %s, again.\n' "$c" > "$T/journal/handoffs/2026-03-02-dream.md"
"$P" ingest "$T/journal/handoffs/2026-03-02-dream.md" >/dev/null
ok "repeat: a seen-again note on a raised one isn't a raise (not dropped after one ask)" '"$P" show "$c" | grep -q "^## $c · raised"'
ok "repeat: it's raised a second time (3 days after the real raise)" '"$P" next | grep -q "$c"'
ok "repeat: a seen-again note today doesn't block today's raise" '[ -n "$("$P" next)" ]'
exit $fail
