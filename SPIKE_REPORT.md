# SPIKE_REPORT — todoro (Pomodoro in Blood, Kan backend)

**Date:** 2026-12-31 · **Blood:** 0.0.28 (`#43475fb3`), installed via mise
GitHub backend · **Tier 1 host:** vulcan (macOS 27.3.1, Xcode 27.3)
· Brief: homelab `docs/plans/todoro-bloodlang-spike.md`

## Verdict: GO-WITH-CHANGES

Blood is viable **today** for this shape of app on macOS: HTTPS+JSON client,
write path, native UI, concurrency, SQLite persistence, and a 25-min-granular
timer all worked end-to-end in a real (if small) vertical slice, verified
against the live Kan instance. "With changes" because: (1) Blood is
pre-alpha — APIs will break before 1.0, budget for pin bumps; (2) the TLS
stack is explicitly unaudited (AWS-LC wrapper is new); (3) the UI has real
friction (Spaceman tiles the window fullscreen, no tray, plaintext
API-key field);
(4) the slice's synchronous HTTP-in-handler design needs the fork pattern
(P5 proved it exists) before it feels right. None of these block personal
use on Tier 1; all of them block calling this production-ready.

## Probe results (against the brief's stated criteria)

| Probe | Result | Evidence |
|---|---|---|
| P1 HTTP+TLS | **PASS** | Live `GET /workspaces` over HTTPS (AWS-LC `tls.awslc` + `http.tls.Live` + `ClientFetch`, `allow_private_ips`), typed parse; stub test green. Note network path: hostname resolves to LAN address (the LAN address) from vulcan — private-IP opt-in required and works. |
| P2 JSON | **PASS** | Live board payload → minimal typed structs (123 lists / 1,098 cards; unknown fields tolerated); `std.json.encode` of comment payload byte-exact. |
| P3 Write path | **PASS** | Blood POST comment (201) + PATCH title (200) on disposable card; re-read verified. App-level write-back (re-read → increment → PATCH → comment) stub-tested and live-verified in the slice. |
| P4 UI | **PASS with friction** | Window + countdown + Start/Pause/Reset render and respond (screenshot-verified). Must-haves present (countdown visible unfocused). Feature audit: **tray — absent** (no API found); **always-on-top — only via low-level `FloatingPanel`/`open_layer`, not `ui.app.run`**; **notifications — `ui.desktop` exists (macOS notifications per catalog), not wired in slice**; **sound — `audio`/`audio.sfx` packages exist, not wired**. Friction: requested 520×600 window measured 2548×1398 — **Spaceman tiling** (`layout="dwindle"`, `float_new_windows=false`) expands every new window to fill the workspace; not a Blood geometry bug. Fixed 2026-12-31: `spaceman rules add --title izuru --float` → window floats at native 520×600 (measured). Title text still clips under traffic lights (top padding). |
| P5 Concurrency | **PASS** | Scoped `fork` HTTP (~255 ms) while main thread ticked at 50 ms: worst tick gap 51 ms (< 100 ms criterion). Structured concurrency + `try` in fork works as documented. |
| P6 Persistence | **PASS** | Config file round-trips and is created **0600 by default** (`-rw-------`, mode 33152) — no chmod API needed for new files. Caveat: overwriting a pre-existing 0644 file keeps its mode; slice always creates fresh. SQLite (`sql.sqlite.Open`, WAL) log persists across runs (row ids 1→2). No chmod found in `std.sys.Fs` map. |
| P7 Timer substrate | **PASS (partial)** | Monotonic clocks accurate: 20×100 ms sleeps measured 2017 ms by both `std.time.Timer` and `perf.now_ns`. Suspend itself **untested** (won't `pmset sleepnow` the always-on host from an agent); slice mitigates by deadline-based remaining-time computation (missed ticks can't drift it). `cmds.after` behavior across system sleep remains an open risk to close on a Tier-1/3 host where suspending is safe. |

Live slice verification (2026-12-31, disposable `todoro-spike` board):
config screen → Load boards → pick board/list/card → Start 6 s test
pomodoro → completion wrote title `1 🍅` → `2 🍅`, posted comment
`🍅 Pomodoro complete — … <!-- todoro:<card>:<ts> -->`, SQLite row
`synced=1`. All verified via API re-read + activity feed after the fact.

## Pomello feature-parity matrix

| Feature | Kan mapping | Status |
|---|---|---|
| Connect account, select board/list, pick task | API key config; workspace→board→list→card | Implemented |
| Timer dial, task mode, pause/resume | `ui` countdown (deadline-based) | Implemented |
| Short break / long break after 4 | Local state machine (config durations) | Implemented |
| Void pomodoro (logged, optional reason) | Comment + fractional credit (settled rule) | Implemented (reason prompt: not yet) |
| Title pomodoro count | Operator convention `<amount> 🍅` prefix | Implemented (reproduces reference format) |
| Log events in card comments | `POST /cards/{id}/comments` | Implemented (complete/void events) |
| Productivity stats | Local SQLite log → stats view | Implemented (rolling 24h/7d, not calendar) |
| Mark task complete | Card PATCH move to `Done` list | Implemented |
| Notes (general/distraction types) | Comment variants | Not implemented (SHOULD) |
| Create task from app | `POST /cards` exists | Not implemented (SHOULD) |
| Keyboard shortcuts / keyboard-only use | `ui` key handling not probed | Not implemented (SHOULD basic) |
| Per-board/list option overrides, regex filters | Local config | Skipped (by design) |
| Pomello cloud account / synced stats | — (local log replaces) | Skipped (by design) |
| Archive card on completion | Kan archive API exists | Skipped |

## Reference-card observations (`cd0000000001`)

Title `2¾ 🍅 A Tour of Something`; amount = pomodoros (its imported Pomello Log
says "Total time spent: 1 hour and 10 minutes" ≈ 2¾ × 25 min). Board-wide
convention (247 cards): `<mixed-fraction> 🍅 <title>`, eighth granularity.
Slice reproduces it exactly (integer-eighths internally, canonical glyph
rendering, tolerant parse of hand-edited decimals, re-read before write).
Labels/checklists on the card are workflow/content, not the counter —
slice doesn't repurpose them.

## Blood friction log

- **Dependency ceremony is heavy but scripted.** `http` needs caps +
  grants for tls/schedule; HTTPS additionally needs `http.tls` +
  `tls.awslc` + `crypto.awslc` (FFI) layers, each pulling printed
  flags/grants. `blood pkg add` tells you exactly what to paste — good —
  but a newcomer faces ~6 manifest edits before a first HTTPS call.
  Private-IP targets refused by default (`allow_private_ips` opt-in) —
  correct default, one more knob to learn.
- **Ownership checker is strict in daily life:** `let` is mutable (no
  `let mut`), read-borrow params can't move out (clone or `move`),
  slicing returns views that can't escape (`.clone()`), mut params need
  `mut` at call sites, linear `Task` must be consumed on every path.
  All refusals come with precise hints — friction is real but *legible*.
  The checker caught real bugs in probe code (use-after-move patterns).
- **Error-type plumbing is verbose:** two-error helpers can't `try`
  into a fork without catching one by hand (P5 `??` fallback); catch
  patterns must enumerate enum variants exhaustively
  (`ClientError.Request|Response`, four `InvalidHeader` variants).
  `blood lint` flags the inevitable catch-alls as warnings
  (`silent_catch`, `empty_catch_swallow`) even when the status line
  handles them — slice has 4 such warnings, all intentional.
- **UI:** `ui.app.run` ignored requested 520×600 (opened near-fullscreen),
  title clipped under macOS traffic lights, no tray API, always-on-top
  only via low-level layer windows, simple text field shows the API key
  in plaintext (no password masking found in `FieldSpec`/simple field —
  slice limitation, fix post-spike). Buttons/text/fields otherwise render
  and respond; accessibility tree is real (automation clicked by element
  name). Binary sizes are excellent: UI probe 2.1 MB, full app
  (http+TLS+SQLite+UI) **8.7 MB release**; startup <1 s to window.
- **Docs are strong:** `blood guide <topic>` (bundled, version-exact),
  package READMEs in the cache, `blood map/show` for signatures. The
  generated `AGENTS.md` in new projects is a nice touch. Docs occasionally
  lag the checker (e.g. `sql.query` from memory vs actual `query_one` —
  map/show resolves it in seconds).
- **TLS/crypto:** `tls.awslc`/`crypto.awslc` work against Kan's real
  cert chain today; upstream marks them early/unaudited (thin wrapper
  over AWS-LC). Fine for a personal homelab client; not a production
  endorsement.
- **Tests:** stub HTTP (`Client.Stub`), deterministic clocks
  (`Clock.Fixed/Test`), MemFs — the effect system genuinely makes the
  client/test split clean. 17 tests pass; incremental check is fast.

## Kan friction log

- No `GET /boards` and no card-list endpoint: board payload embeds
  everything (123 lists / 1,098 cards on Web Development) — parse-derived
  minimal types, watch payload size.
- Comments: POST-only collection; read back via activities feed (paginated,
  includes bodies) or single-comment GET.
- `POST /cards` requires `description` + `labelPublicIds` +
  `memberPublicIds` + `position` despite spec marking them optional
  (validation errors name each missing field — discoverable, annoying).
- OpenAPI omits `security` on some ops that still 401 live.
- Rate limit **600 req/min per key → 429** (docs verified; the
  100/min→401 figure in early drafts was wrong).

## Recommendation & fallback

**GO-WITH-CHANGES** for continued development as a personal macOS app
(Tier 1). Changes needed before trusting it daily: masked key entry (or
don't echo the stored key), notification/sound on completion
(`ui.desktop`/`audio`), fork-based async writes (P5 pattern), window padding under Spaceman, offline queue with dedup (already
id-tagged comments), and a Blood pin-bump drill (`blood rewrite`).

**NO-GO** for: production/distributed use (pre-alpha churn + unaudited
TLS), Windows-first (Tier 2 untested, upstream experimental), tray-centric
UX (no tray API).

Fallback comparison (rough, to full Pomello parity minus cloud account):
Blood path ≈ 1–2 more weeks part-time from this slice, mostly hardening.
Rust (`iced`/`egui` + `reqwest` + `rusqlite`) ≈ 2–3 weeks, trading Blood's
churn risk for ecosystem maturity (tray, masking, notifications all
off-the-shelf) at roughly similar effort. Odin + raylib + ImGui ≈ similar
to Rust with more hand-rolled HTTP/JSON. Blood's edge in this spike was
testability (effects/stubs) and iteration speed; its tax is platform
surface (tray/geometry) and pre-1.0 breakage.

Tier 2 (apollo/Windows) and Tier 3 (CachyOS/Omarchy) remain unprobed —
exploratory per brief, after Tier-1 hardening.

## Open questions for the operator

1. Partial-session credit rule — settled in brief (nearest ⅛); confirm
   the slice's void-comment wording/timestamp format is acceptable.
2. The disposable `todoro-spike` board + P3 card still exist on Kan
   (card now reads `2 🍅 P3 probe card (disposable)` with probe comments).
   Delete them, or keep as the test fixture for further verification?
3. Default pomodoro/break durations and "long break after 4" — keep
   Pomello defaults (25/5/15-after-4)? (Slice: 25m/5m/20m config.)
4. Is a masked key field a blocker for daily use, or is env/config-file
   entry (0600) acceptable for v1?
5. Tier 2/3 timing: probe apollo/CachyOS soon while Blood 0.0.28 notes
   are fresh, or after Tier-1 hardening?
