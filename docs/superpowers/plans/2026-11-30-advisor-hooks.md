# Advisor hooks (Phases 0 and 1) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Learn whether subagents can use the advisor, then instruct all agents to call it on non-trivial work and log compliance per turn.

**Architecture:** A throwaway probe answered three unknowns. Two bash hooks follow: `inject-advisor.sh` adds the instruction (UserPromptSubmit and SubagentStart) and `log-advisor.sh` writes per-turn metrics on Stop and SubagentStop. Both fail open and never block. Phase 2 (gates) waits for a week of data.

**Tech Stack:** bash, jq, Claude Code hooks (`settings.json`), test scripts in the style of `hooks/test-require-ponytail.sh`.

**Spec:** `docs/superpowers/specs/2026-11-30-advisor-hooks-design.md`

**Status:** Tasks 1 to 4 done 2026-11-30 (review round 1 and medium code-review fixes applied: builders skipped by the injector). Only the Phase 2 checkpoint remains, after 2026-12-07.

## Global Constraints

- Hooks fail open: exit 0 on a missing transcript, missing `jq`, unparseable input or a log write failure, with nothing on stderr (`exec 2>/dev/null` on line 2). Tests capture `2>&1` and assert empty output.
- `inject-advisor.sh` and `log-advisor.sh` never exit 2.
- Logs live in `~/.claude/state/` (untracked): `advisor-metrics.jsonl`. Tests override paths with `ADVISOR_METRICS_LOG` and shorten the recheck with `ADVISOR_RECHECK_SECS`.
- No comments in new files (repo rule). Create and change files only with Write/Edit or REPL `write()`/`edit()`.
- Do not commit (repo rule: only `/dotfiles-release` commits).
- Gates active while editing: `require-ponytail.sh` blocks code-file edits (including `hooks/*.sh`) until the `ponytail` skill is loaded.
- Phase 2 analysis keeps the last row per (session_id, agent_id, turn), because Stop can fire twice for one turn.

## Review Focus

- Slash-command prompts (`<command-message>` content) start a new turn. Pinned in `test-log-advisor.sh` (`slash`).
- Task-notification, meta and tool_result user entries do not reset the turn. Pinned (`notif`, `meta`, `toolres`).
- Unwritable log directory, missing transcript and invalid stdin stay silent with exit 0. Pinned.
- A subagent's counts come from `agent_transcript_path`, never the main transcript. Pinned (`main` plus `agent_transcript_path` case).
- The advisor entry can lag the Stop event. Pinned (`lag`).
- Hook output is a single valid JSON object or nothing. Pinned in `test-inject-advisor.sh`.

---

### Task 1: Probe subagent facts (Phase 0) — done

**Files:**
- Create then delete: `hooks/probe-agents.sh`; temporary `SubagentStart`, `SubagentStop` and `PreToolUse` (matcher `''`) entries in `settings.json`.
- Modify: spec "Probe outcome" section.

**Interfaces:**
- Produces: the outcomes recorded in the spec: (a) Haiku and Sonnet subagents have and use `advisor` (evidence: `server_tool_use` in their own transcripts, not their self-report); (b) `SubagentStop` carries `agent_transcript_path` (own file) next to the main `transcript_path`; `SubagentStart` has neither a model field nor a transcript path; (c) `SubagentStart` and `SubagentStop` reach settings.json hooks. `SubagentStart` `additionalContext` is verified in Task 4. `SubagentStop` blocking is documented, not tested.

- [x] **Step 1: Write the probe hook** — logs hook stdin rows to `state/advisor-probe.jsonl`, exit 0.
- [x] **Step 2: Register on SubagentStart, SubagentStop and PreToolUse (matcher `''`, only rows with an `agent_id`)**.
- [x] **Step 3: Run one Haiku and one Sonnet subagent** with: `List the exact names of every tool available to you, then call the advisor tool once, then reply with the word done.`
- [x] **Step 4: Print each probe row's `keys`**, not a fixed projection: `jq -c '[.hook_event_name, (keys | join(","))]' ~/.claude/state/advisor-probe.jsonl`.
- [x] **Step 5: Check evidence in the subagent transcripts**, not in the replies: `jq -c 'select(.message.content[]?.name == "advisor") | .type' <agent_transcript_path>`; compare the `SubagentStop` row's `transcript_path` with `agent_transcript_path`.
- [x] **Step 6: Record the outcome in the spec.**
- [x] **Step 7: Remove the probe**: delete the three settings entries, `hooks/probe-agents.sh` and the probe log. Check `jq . ~/.claude/settings.json` parses, no PreToolUse entry has matcher `''`, and `git diff settings.json` shows only later hook entries.

Dropped from the first draft: a `SubagentStart additionalContext` probe (settled live in Task 4) and a `SubagentStop` blocking probe (an unguarded `exit 2` can loop forever; it is a Phase 2 question).

---

### Task 2: Metrics logger `log-advisor.sh` — done

**Files:**
- Create: `hooks/test-log-advisor.sh`, `hooks/log-advisor.sh`

**Interfaces:**
- Consumes: hook stdin JSON with `hook_event_name`, `session_id`, `transcript_path`, optional `agent_transcript_path`, `agent_id`, `agent_type`.
- Produces: one JSON line appended to `$ADVISOR_METRICS_LOG` (default `~/.claude/state/advisor-metrics.jsonl`): `{ts,event,session_id,agent_id,agent_type,turn,mutations,tools,advisor,advisor_before_first_mutation}`. `turn` is the `uuid` of the turn-start user entry (null when none). Exit 0 always.

- [x] **Step 1: Write the failing test**

```bash
#!/usr/bin/env bash
hook="$(dirname "$0")/log-advisor.sh"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
export ADVISOR_METRICS_LOG="$tmp/log" ADVISOR_RECHECK_SECS=0
prompt='{"type":"user","uuid":"p1","message":{"content":"do x"}}'
slash='{"type":"user","uuid":"p2","message":{"content":"<command-message>x</command-message>"}}'
notif='{"type":"user","uuid":"n1","message":{"content":"<task-notification>done</task-notification>"}}'
meta='{"type":"user","isMeta":true,"message":{"content":"Another session said hi"}}'
toolres='{"type":"user","message":{"content":[{"type":"tool_result","content":"ok"}]}}'
adv='{"type":"assistant","message":{"content":[{"type":"server_tool_use","name":"advisor","input":{}}]}}'
vwrite='{"type":"assistant","isVirtual":true,"message":{"content":[{"type":"tool_use","name":"Write","input":{}}]}}'
tool() { jq -nc --arg n "$1" '{type:"assistant",message:{content:[{type:"tool_use",name:$n,input:{}}]}}'; }
mk() { local n=$1; shift; printf '%s\n' "$@" > "$tmp/$n.jsonl"; }
fail=0
expect() {
  local tr=$1 assertion=$2 extra=$3
  [ -n "$extra" ] || extra='{}'
  : > "$ADVISOR_METRICS_LOG"
  jq -n --arg t "$tmp/$tr.jsonl" --argjson e "$extra" '{hook_event_name:"Stop",session_id:"s1",transcript_path:$t} + $e' | bash "$hook" 2>/dev/null
  [ $? = 0 ] || { echo "FAIL exit: $tr"; fail=1; return; }
  jq -e "$assertion" "$ADVISOR_METRICS_LOG" >/dev/null 2>&1 || { echo "FAIL $tr: $assertion"; cat "$ADVISOR_METRICS_LOG"; fail=1; }
}
mk adv_first "$prompt" "$adv" "$(tool Edit)"
mk adv_last "$prompt" "$(tool Edit)" "$adv"
mk three "$prompt" "$(tool Read)" "$(tool Read)" "$(tool Edit)" "$(tool Write)" "$(tool NotebookEdit)"
mk reads "$prompt" "$(tool Read)"
mk prev "$adv" "$prompt" "$(tool Edit)"
mk notif "$prompt" "$(tool Edit)" "$notif" "$(tool Edit)"
mk meta "$prompt" "$(tool Edit)" "$meta" "$(tool Edit)"
mk toolres "$prompt" "$(tool Edit)" "$toolres" "$(tool Edit)"
mk slash "$prompt" "$(tool Edit)" "$slash" "$(tool Edit)"
mk virt "$prompt" "$vwrite"
mk noprompt "$(tool Edit)"
mk lag "$prompt" "$(tool Edit)"
mk noisy "$prompt" "$(tool Edit)"; echo 'not json' >> "$tmp/noisy.jsonl"
: > "$tmp/empty.jsonl"
expect adv_first '.advisor == 1 and .mutations == 1 and .advisor_before_first_mutation == true'
expect adv_last '.advisor == 1 and .advisor_before_first_mutation == false'
expect three '.mutations == 3 and .tools == 5 and .advisor == 0 and .advisor_before_first_mutation == false'
expect reads '.mutations == 0 and .tools == 1 and .advisor_before_first_mutation == null'
expect prev '.advisor == 0 and .mutations == 1'
expect notif '.mutations == 2 and .turn == "p1"'
expect meta '.mutations == 2'
expect toolres '.mutations == 2'
expect slash '.mutations == 1 and .turn == "p2"'
expect virt '.mutations == 1'
expect noisy '.mutations == 1'
expect noprompt '.mutations == 1 and .turn == null'
expect adv_first '.event == "Stop" and .session_id == "s1" and .agent_id == null and has("ts") and .turn == "p1"'
expect adv_first '.agent_id == "a1" and .agent_type == "general-purpose"' '{"agent_id":"a1","agent_type":"general-purpose"}'
expect empty '.mutations == 0'
mk main "$prompt"
expect adv_first '.mutations == 1 and .advisor == 1' "$(jq -nc --arg t "$tmp/main.jsonl" --arg a "$tmp/adv_first.jsonl" '{transcript_path:$t, agent_transcript_path:$a}')"
(sleep 0.3; printf '%s\n' "$adv" >> "$tmp/lag.jsonl") &
ADVISOR_RECHECK_SECS=1 expect lag '.advisor == 1 and .advisor_before_first_mutation == false'
wait
: > "$ADVISOR_METRICS_LOG"
out=$(echo '{"transcript_path":"/nonexistent/t.jsonl"}' | bash "$hook" 2>&1); rc=$?
{ [ $rc = 0 ] && [ -z "$out" ] && [ ! -s "$ADVISOR_METRICS_LOG" ]; } || { echo "FAIL: missing transcript must be silent exit 0 with no row"; fail=1; }
out=$(echo 'not json' | bash "$hook" 2>&1); rc=$?
{ [ $rc = 0 ] && [ -z "$out" ]; } || { echo "FAIL: bad stdin must be silent exit 0: $out"; fail=1; }
out=$(jq -n --arg t "$tmp/adv_first.jsonl" '{transcript_path:$t}' | ADVISOR_METRICS_LOG=/nonexistent/dir/log bash "$hook" 2>&1); rc=$?
{ [ $rc = 0 ] && [ -z "$out" ]; } || { echo "FAIL: unwritable log must be silent exit 0: rc=$rc out=$out"; fail=1; }
[ $fail = 0 ] && echo "ALL PASS"
exit $fail
```

- [x] **Step 2: Run it to verify it fails**

Run: `bash ~/.claude/hooks/test-log-advisor.sh`
Expected: 20 `FAIL` lines (hook missing, bash exits 127). Seen.

- [x] **Step 3: Write the logger**

```bash
#!/usr/bin/env bash
exec 2>/dev/null
in=$(cat)
tp=$(jq -r '.agent_transcript_path // .transcript_path // empty' <<<"$in")
[ -f "$tp" ] || exit 0
log=$ADVISOR_METRICS_LOG
[ -n "$log" ] || log=$HOME/.claude/state/advisor-metrics.jsonl
secs=$ADVISOR_RECHECK_SECS
[ -n "$secs" ] || secs=1
row() { jq -Rnc --argjson in "$in" '[inputs | fromjson?] as $t
  | def real: .type == "user" and .isCompactSummary != true and .isMeta != true and (.message.content | type) == "string" and ((.message.content | startswith("<") | not) or (.message.content | startswith("<command-message>")));
  ($t | to_entries | map(select(.value | real)) | (last.key // -1)) as $s
  | [$t[$s + 1:][] | select(.type == "assistant") | .message.content[]? | select(.type == "tool_use" or .type == "server_tool_use")] as $calls
  | ($calls | to_entries | map(select(.value.name | IN("Edit", "Write", "NotebookEdit"))) | .[0].key) as $m
  | ($calls | to_entries | map(select(.value.name == "advisor")) | .[0].key) as $a
  | {ts: (now | todate), event: $in.hook_event_name, session_id: $in.session_id, agent_id: $in.agent_id, agent_type: $in.agent_type,
     turn: (if $s >= 0 then $t[$s].uuid else null end),
     mutations: ($calls | map(select(.type == "tool_use" and (.name | IN("Edit", "Write", "NotebookEdit")))) | length),
     tools: ($calls | map(select(.type == "tool_use")) | length),
     advisor: ($calls | map(select(.name == "advisor")) | length),
     advisor_before_first_mutation: (if $m == null then null else ($a != null and $a < $m) end)}' "$tp"; }
r=$(row)
[ -n "$r" ] || exit 0
if jq -e '.mutations >= 1 and .advisor == 0' <<<"$r" >/dev/null; then
  sleep "$secs"
  r=$(row)
  [ -n "$r" ] || exit 0
fi
mkdir -p "$(dirname "$log")"
printf '%s\n' "$r" >> "$log"
exit 0
```

- [x] **Step 4: Run it to verify it passes**

Run: `bash ~/.claude/hooks/test-log-advisor.sh`
Expected: `ALL PASS`. Seen.

---

### Task 3: Instruction injector `inject-advisor.sh` — done

**Files:**
- Create: `hooks/test-inject-advisor.sh`, `hooks/inject-advisor.sh`

**Interfaces:**
- Consumes: hook stdin JSON with `hook_event_name` and optional `agent_type`.
- Produces: stdout `{"hookSpecificOutput":{"hookEventName":<event>,"additionalContext":<text>}}` for `UserPromptSubmit` and `SubagentStart`; empty otherwise and for skipped agent types. Exit 0 always.

No `PreToolUse` branch: `SubagentStart` context works (Task 4), and a second `updatedInput` hook next to `inject-ponytail-agent.sh` has unverified merge behavior. If `SubagentStart` context ever stops working, extend `inject-ponytail-agent.sh` instead of adding a hook.

- [x] **Step 1: Write the failing test**

```bash
#!/usr/bin/env bash
hook="$(dirname "$0")/inject-advisor.sh"
fail=0
check() {
  local name=$1 input=$2 assertion=$3 out rc
  out=$(printf '%s' "$input" | bash "$hook" 2>&1); rc=$?
  [ $rc = 0 ] || { echo "FAIL exit $rc: $name"; fail=1; return; }
  if [ "$assertion" = EMPTY ]; then
    [ -z "$out" ] || { echo "FAIL want empty: $name: $out"; fail=1; }
  else
    jq -e "$assertion" <<<"$out" >/dev/null 2>&1 || { echo "FAIL $name: $assertion: $out"; fail=1; }
  fi
}
check ups '{"hook_event_name":"UserPromptSubmit","prompt":"hi"}' '.hookSpecificOutput | .hookEventName == "UserPromptSubmit" and (.additionalContext | test("call advisor"))'
check start '{"hook_event_name":"SubagentStart","agent_type":"general-purpose"}' '.hookSpecificOutput | .hookEventName == "SubagentStart" and (.additionalContext | test("call advisor"))'
check start-empty-type '{"hook_event_name":"SubagentStart","agent_type":""}' '.hookSpecificOutput.hookEventName == "SubagentStart"'
check start-explore '{"hook_event_name":"SubagentStart","agent_type":"Explore"}' EMPTY
check start-plan '{"hook_event_name":"SubagentStart","agent_type":"Plan"}' EMPTY
check start-investigator '{"hook_event_name":"SubagentStart","agent_type":"caveman:cavecrew-investigator"}' EMPTY
check start-reviewer '{"hook_event_name":"SubagentStart","agent_type":"caveman:cavecrew-reviewer"}' EMPTY
check start-builder '{"hook_event_name":"SubagentStart","agent_type":"caveman:cavecrew-builder"}' EMPTY
check other-event '{"hook_event_name":"Stop"}' EMPTY
check pretool '{"hook_event_name":"PreToolUse","tool_name":"Agent","tool_input":{"prompt":"x"}}' EMPTY
check empty-stdin '' EMPTY
check bad-json 'not json' EMPTY
[ $fail = 0 ] && echo "ALL PASS"
exit $fail
```

- [x] **Step 2: Run it to verify it fails** — bash exits 127 on every case. Seen.

- [x] **Step 3: Write the injector**

```bash
#!/usr/bin/env bash
exec 2>/dev/null
in=$(cat)
text='If this task is non-trivial (three or more edits, several files, or an approach you have not settled), call advisor before your first tool call and again before you finish. Skip it for typo-sized or purely reactive work.'
event=$(jq -r '.hook_event_name // empty' <<<"$in")
case $event in
  UserPromptSubmit|SubagentStart) ;;
  *) exit 0 ;;
esac
case $(jq -r '.agent_type // ""' <<<"$in") in
  Explore|Plan|claude-code-guide|statusline-setup|*investigator|*reviewer|*builder) exit 0 ;;
esac
jq -nc --arg e "$event" --arg t "$text" '{hookSpecificOutput:{hookEventName:$e,additionalContext:$t}}'
exit 0
```

- [x] **Step 4: Run it to verify it passes** — `ALL PASS`. Seen.

---

### Task 4: Register, document, verify live — done

**Files:**
- Modify: `settings.json`, `README.md`, spec status line.

- [x] **Step 1: Register** `inject-advisor.sh` on `UserPromptSubmit` and `SubagentStart`, `log-advisor.sh` on `Stop` and `SubagentStop`, each as `bash ~/.claude/hooks/<name>`.
- [x] **Step 2: Update the README** (layout row, two hook-table rows, measurement line under `advisorModel`).
- [x] **Step 3: Live check** — a Haiku subagent quoted the injected sentence from its `SubagentStart` context, and a `SubagentStop` row for it appeared in `state/advisor-metrics.jsonl` with its own counts. The `UserPromptSubmit` injection showed up in the next turn's context.
- [x] **Step 4: Run every hook test**: all `ALL PASS`.
- [x] **Step 5: Leave uncommitted**; spec status set to "Phase 1 running since 2026-11-30".

## Phase 2 checkpoint (not a task)

After 2026-12-07 and at least 20 non-trivial turns (`mutations >= 3`), deduplicate rows by last per (session_id, agent_id, turn), compute the compliance and before-first-mutation shares with `jq` from `state/advisor-metrics.jsonl`, and apply Rules A to C of the spec. Gates get their own plan.

Watch item: `council-review` spawns 5 to 12 subagents that now receive the instruction. Check the metrics for `advisor` counts on those rows; if they call Opus each, narrow the injection.
