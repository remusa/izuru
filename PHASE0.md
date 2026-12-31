# Phase 0 findings — todoro spike (2026-12-31)

Brief: homelab `docs/plans/todoro-bloodlang-spike.md` (PR #1552).
Status: **awaiting operator OK on scope before any probe code.**

## Toolchain (Tier 1 host: vulcan)

- Blood installed via **mise GitHub backend**, pinned in `mise.toml`:
  `"github:anomalyco/blood" = "0.0.28"` → `blood 0.0.28 (#43475fb3, store vintage #b6a0044a)`.
  Asset auto-matched: `blood-0.0.28-macos-arm64.tar.gz` (144.5 MB download).
  No curl-pipe installer needed; version bumps are one `mise use` line.
- Smoke test in a scratch project (not committed): `blood new hello` →
  `blood test` (1 passed) → `blood run` prints `hello from hello`.
  `blood new` also drops an `AGENTS.md` into the project — Blood ships
  agent guidance; read it before writing code (Phase 1).
- Host prerequisites: macOS 27.3.1, Xcode 27.3 — exceeds Blood's stated
  macOS 15+ / Apple Silicon / Xcode CLT 16.3+ requirements. ✔

## Kan API (verified live, read-only; details in brief Phase 0 #2)

- Spec: `GET /api/v1/openapi.json` (58 paths, served unauthenticated).
- Auth `Authorization: Bearer kan_…`; rate limit **600 req/min per key → 429**.
- Flow endpoints all exist: workspaces → workspace boards → board payload
  (embedded `lists[].cards[]`, labels) → card GET/PATCH → comment POST →
  activities GET. No card-list endpoint; no comments list endpoint.
- Token source for the spike: the `KAN_API_TOKEN` environment variable,
  read at runtime, never committed. (`kanboard.api_token` is a different app.)

## Pomello feature enumeration (pomelloapp.com/help, 2026-12-31)

Pomello defaults (per its help): **add pomodoro count to card title, log
events in card comments, track productivity stats** — independently
toggleable per board/list. Note the operator's board convention
(`2¾ 🍅 Title`, fractional pomodoros in eighths) is *not* Pomello's default
title marker; the brief's settled format wins.

| Pomello feature | Kan mapping | Verdict |
|---|---|---|
| Connect account, select board/list, pick task | API key config; workspace→board→list→card flow | **MUST** |
| Timer dial, task mode, pause | Blood `ui` countdown (P4/P5 probes) | **MUST** |
| Short break after each pomodoro; long break after 4 valid | Local timer state machine | **MUST** |
| Void pomodoro (cancel + logged, optional reason) | Comment + fractional credit (settled rule) | **MUST** |
| Title pomodoro count | Operator convention: `<amount> 🍅` prefix, +1/credit-eighths | **MUST** |
| Log events in card comments | `POST /cards/{id}/comments` (exists ✔) | **MUST** |
| Productivity stats (pomodoros, distractions) | Local log → stats view (no Pomello cloud account) | **MUST** (local only) |
| Mark task complete (+optional archive on move) | Card PATCH `listPublicId` move; archive API exists | **MUST** move / SKIP archive |
| Notes: general / internal distraction / external distraction | Comment text variants | SHOULD |
| Create task from app (title/desc/labels/list params) | `POST /cards` exists ✔ | SHOULD |
| Keyboard shortcuts (customizable, keyboard-only use) | Blood `ui` key handling TBD in P4 | SHOULD (basic) / SKIP panel |
| Per-board/list option overrides + regex list filters | Local config | SKIP for spike |
| Dashboard extras, Pomello cloud account + sync stats | — (self-hosted local log replaces) | SKIP |
| Estimates on tasks | Unclear Pomello has native estimates; Kan card has dueDate only | SKIP unless Phase 1 evidence |

Unsure / to confirm at gate: Pomello's exact default title-marker format
(operator convention supersedes regardless); whether "valid pomodoro =
timer reached zero" interacts with void-credit (brief's fractional rule
already decided); distraction-stats parity (local log can carry the type).

## Kan gaps already known (friction-log seeds)

- No `GET /boards`, no card-list endpoint — board payload is the source
  (Web Development board: 123 lists embedded; watch payload size).
- No comments list endpoint — read via activities feed or single GET.
- OpenAPI `security` omitted on some ops that still 401 live.

## Proposed scope call

Phase 1 probes P1–P7 on vulcan as briefed; slice = MUST rows only.
Tier 2 (apollo/Windows) and Tier 3 (CachyOS/Omarchy) remain exploratory
probes after the Tier-1 slice, per the brief's tiering.

**Next step needs operator OK** (per brief gate) before probe code.
