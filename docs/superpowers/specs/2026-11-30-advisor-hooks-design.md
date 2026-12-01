# Advisor hooks for all agents: design

Date: 2026-11-30. Status: approved; Phase 0 done, Phase 1 running since 2026-11-30 (review the log after 2026-12-07). Origin: council-review of 2026-11-29/30 (full council, Opus devil's advocate).

## Intent

Every agent (main session and subagents) should call the `advisor` tool before starting its approach and before declaring done, when the task is big or complex enough. Today Sonnet never calls it unprompted (0 calls in 2 days), and no hook reminds agents or measures whether they do.

Success looks like: on non-trivial turns, advisor calls happen at both moments, in the main session and in subagents that have the tool, at a cost the user accepts (each call is about 80 s and Opus tokens over the whole transcript). Typo-sized turns are left alone.

What the user said: all agents, always, before approach and before done, only for valid size/complexity. Assumed, not confirmed: the initial size thresholds below, and that a one-week measurement phase is acceptable before enforcing.

## Established facts

- A hook cannot call the advisor. It can block (exit 2, stderr goes back to the model) or inject text.
- Advisor calls appear in the transcript as an assistant entry with a `server_tool_use` block named `advisor`. The entry can lag by seconds.
- A PreToolUse block message is stored as a user `tool_result` in the transcript, so a hook can detect its own earlier block (verified live).
- REPL `write()`/`edit()` appear as virtual `Write`/`Edit` `tool_use` entries.
- Hook stdin carries `session_id`, `transcript_path`, `tool_name`, `tool_input`, and `agent_id` for subagent calls.

## Unknowns that decide the design

1. Do subagents (especially Haiku) have the `advisor` tool?
2. In a subagent hook, does `transcript_path` point to the subagent's own transcript or to the main one?
3. Can `SubagentStop` block, and does `SubagentStart` accept `additionalContext`?

Phase 0 answers these. Nothing about subagent enforcement is built before then.

## Design

### Phase 0: probe (throwaway)

- `hooks/probe-agents.sh` is registered on `SubagentStart`, `SubagentStop` and `PreToolUse`. It appends each event's raw stdin to `state/advisor-probe.jsonl` and always exits 0.
- Run one Haiku and one Sonnet subagent with the prompt: "List your tool names, then call advisor once."
- Read the log and the subagent transcripts. Record the three answers in this spec's "Probe outcome" section.
- Delete the probe hook and its settings entry afterwards.

Decision tree:

| Answer | Consequence |
|---|---|
| Subagent lacks the advisor tool | Subagents are never gated or told to call it. Injection and logging apply to the main session only. |
| Tool present, `transcript_path` is the main transcript | Subagent metrics use entries carrying that `agent_id`; if the transcript has none, subagents get injection only. |
| `SubagentStart` rejects `additionalContext` | Inject through the `PreToolUse` Agent hook (extend the existing `inject-ponytail-agent.sh` pattern). |
| `SubagentStop` cannot block | Subagents get injection and logging only. |

### Phase 1: instruct and measure (warn-only, about one week)

- `hooks/inject-advisor.sh`: on `UserPromptSubmit` (main) and `SubagentStart` or the Agent-prompt hook (subagents), adds this instruction: "If this task is non-trivial (three or more edits, several files, or an approach you have not settled), call advisor before your first tool call and again before you finish. Skip it for typo-sized or purely reactive work."
- `hooks/log-advisor.sh` on `Stop` and `SubagentStop`: reads the transcript, computes per-turn metrics, and appends one JSON line to `state/advisor-metrics.jsonl`. It never blocks and exits 0 on any error.
  - Fields: `event`, `session_id`, `agent_id`, `agent_type`, `mutations` (Edit/Write/NotebookEdit `tool_use` count, virtual ones included), `tools` (all `tool_use` count), `advisor` (count), `advisor_before_first_mutation` (bool).

### Phase 2: enforce only what the log shows is ignored

Built only after Phase 1 data exists. Starting thresholds (to tune from the log, not verified):

- Non-trivial turn: `mutations >= 3`.
- Compliance: share of non-trivial turns with `advisor >= 1`.
- Rule A: if compliance is 70% or more, build no gate.
- Rule B: if compliance is below 70%, add a Stop/SubagentStop gate. It blocks once per agent per turn when `mutations >= 3` and `advisor == 0`, guarded by `stop_hook_active`.
- Rule C: among non-trivial turns that did call the advisor, if `advisor_before_first_mutation` is below 50%, add a PreToolUse gate on the third mutating call (not the first), once per turn.
- Cap: at most one gate-forced advisor call per agent per turn. Subagent gates exist only if Phase 0 confirmed the tool and a readable transcript.
- Safety valve: a gate never blocks twice for the same turn, so a retry always goes through. Every gate fails open on a missing or unparseable transcript and logs why.

## Non-goals

- Judging whether the advice was good or was applied.
- Classifying task size from prompt text.
- Cost accounting beyond the metrics log.
- Forcing a call before the first tool for every task. No hook can see "approach start"; only the instruction in Phase 1 reaches that moment.

## Error handling

All new hooks fail open: missing `jq`, missing transcript, unparseable lines (`fromjson?`), or a log write failure end in exit 0 with no stderr noise. Logging goes through `mkdir -p` and a redirect whose errors are discarded.

## Testing

Per hook, a `test-*.sh` in the style of `test-require-ponytail.sh`, with fixture transcripts built from the real block shapes above. Each test is seen failing before its hook exists.

- `log-advisor.sh`: counts mutations, tools, advisor calls; turn boundary resets counts; task-notification, meta and tool_result user entries do not reset the turn; `advisor_before_first_mutation` true and false; unparseable lines tolerated; missing transcript exits 0 with no log line.
- `inject-advisor.sh`: emits the instruction JSON on both events; exits 0 on empty input.
- Phase 2 gates get their own tests when built.

## Files

New: `hooks/probe-agents.sh` (deleted after Phase 0), `hooks/inject-advisor.sh`, `hooks/log-advisor.sh`, matching `test-*.sh`, runtime logs in `state/` (untracked). Changed: `settings.json` (hook entries), `README.md`. `CHANGELOG.md` is left for `/dotfiles-release`. Nothing is committed.

## Success criteria and how to verify

- After about one week and at least 20 non-trivial turns, the log yields the compliance percentage and the before-first-mutation percentage.
- Base rate to beat: 0 unprompted calls in 2 days under generic guidance. An explicit per-task instruction is the untested change.
- The decision to build Phase 2 follows Rules A to C above, not a feeling.

## Probe outcome

Run 2026-11-30 with one Haiku and one Sonnet general-purpose subagent.

- **Advisor in subagents:** yes. Both subagents' own transcripts (`<session>/subagents/agent-*.jsonl`) contain a `server_tool_use` block named `advisor`. Do not trust a subagent's self-reported tool list; the Haiku run did not list its tools.
- **Transcript path:** `SubagentStop` stdin has `transcript_path` (the main transcript) and `agent_transcript_path` (the subagent's own file). `SubagentStart` stdin has neither `agent_transcript_path` nor a model field. Subagent logging therefore reads `agent_transcript_path`.
- **`SubagentStart`:** delivered to a settings.json hook with `session_id, transcript_path, cwd, prompt_id, agent_id, agent_type, hook_event_name`. Whether it accepts `additionalContext` is checked live after the injector is registered (see Live check).
- **`SubagentStop` blocking:** documented as possible; not tested (an unguarded block could loop). Phase 2 only.
