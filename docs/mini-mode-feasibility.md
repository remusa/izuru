# Mini-mode feasibility (P8 probe, 2026-12-31)

Pomello's floating timer bar vs Blood `ui` on macOS (vulcan). Probe:
`app/probes/p8.blood` (`blood run app.probes.p8.main`).

## Verdict: feasible, with one honest gap (drag)

| Pomello bar feature | Blood `ui` status |
|---|---|
| Borderless always-on-top bar, every Space | ✅ `WindowKind.FloatingPanel` via `ui.app.Runner` + `Shell.window_with` — measured 380×64 at requested origin, borderless NSPanel over other apps |
| Resize bar ↔ expanded picker | ✅ Re-declaring `WindowSpec` size per shell pass resizes live (measured 380×64 → 380×260 on toggle) |
| Mode-coloured background (task/break/idle) | ✅ `ui.Style` bg per state; keep literal mode text too (never colour alone) |
| Circular minutes badge (+ orbiting seconds dot) | ⚠️ No circle widget found; rounded `ui.Box` pill works today (badge text needs its own dark `ui.Style` — default inherited light-on-light). True circle + orbiting dot = `ui.canvas` drawing, unprobed |
| Grip/menu handle | ✅ Text/button affordance trivial |
| Drag to move | ❌ Host sets no `movableByWindowBackground` (checked `mac/shell_mac.m`), and `Runner`'s Shell exposes no origin setter. Options: (a) low-level `ui.Window.open` loop + `View.on_drag` grip + `Window.set_panel_origin` — APIs exist, more code; (b) accept fixed origin; (c) let Spaceman float/pin it on this host (not portable) |
| Task picker dropdown + keyboard | ✅ State-driven expansion in the same window; `v.key` arrows/Enter/Esc available in-window |
| Inline note while running | ✅ Text field + deadline-based timer (ticks continue via `Cmds.after`) |
| Dashboard separate window | ✅ `Runner` multi-window (`WindowSpec` per WinId) |
| Global hotkeys | ❓ In-window keys only found; system-wide needs FFI (RegisterHotKey pattern from sudare) |
| Sounds | `audio`/`audio.sfx` packages exist (unprobed) |

Measured evidence: panel opened at exactly 380×64 (`izuru, 1000, 1076, 380, 64`
via Accessibility), Expand click resized to 380×260, process stable.
NonActivating panel focus accepts clicks without activating the app —
good for a bar; note entry may want `.Activating` focus variant.

## Recommended build order

1. Bar via Runner FloatingPanel (380×64, mode colours + text, pill badge
   v1; canvas circle badge as polish).
2. Picker expansion (state-driven resize) + keyboard nav.
3. Inline note field (timer keeps running).
4. Drag via low-level loop only if (1)–(3) prove the bar daily-usable;
   otherwise fixed origin is acceptable for a spike.
5. Dashboard window last (canvas weekly chart from the SQLite log).

## App bundle follow-up (2026-12-31, P9)

`scripts/make-app.sh` packages Izuru.app (ad-hoc signed). Findings:

- Bundle binary launched directly works fully (Kan fetch, UI).
- Bundle launched via LaunchServices (`open`, i.e. Dock/Finder) renders
  UI and reads config, but Kan fetches take ~10-40s (vs <1s direct exec)
  — early tests with 3s waits misread this as failure. Env token, file
  key, cwd, HOME and translocation all ruled out; likely system-resolver
  path latency for LaunchServices apps. Functional but sluggish; direct
  exec remains the fast path until understood.
- Notifications remain unverified end-to-end: bare binary reports
  "(notification failed)"; bundle completion flow takes the slow-fetch
  path plus a full card-selection walk, not yet driven to completion.

Do not switch the Homebrew cask to an `app` artifact until the
LaunchServices fetch failure is root-caused.

## Async writes (attempted 2027-01-01, blocked by design)

Goal: move Kan fetches/write-back off the UI thread (P5 proved fork+HTTP
works in a CLI main). In the Runner update closure it does not compile:
`fork` returns a linear `Task` that must be consumed in the same
function/scope, and the handler returns per message — a cross-message
detached task would have to live in State, which must be `Storable`
(linear Task is not). Shared-cell capture by the inline closure *does*
compile (`cell.share()` inside the fork, `with_mutex` polling), so the
remaining obstacle is purely task lifetime. Options if revisited:
(a) spawn a detached worker subcommand process and poll SQLite on Tick
(works but heavyweight; exe path in bundle needs care); (b) restructure
the app loop into one long-lived scope where the handler is a named fn
joining forks per message (still blocks the handler, just on a worker
thread — the UI thread is freed only if the handler itself returns,
which joining prevents). Current synchronous writes (~250 ms on
navigation/completion against a deadline-based timer) are accepted for
the spike.
