# izuru

**Izuru** (いづる) — a Pomodoro timer ("todoro") written in
[Blood](https://github.com/anomalyco/blood), backed by the self-hosted
[Kan](https://github.com/kanbn/kan) board at `kan.example.com`
(a Pomello-style flow: pick a card, run pomodoros on it, the card's
`<amount> 🍅` title prefix accumulates completed pomodoros).

This repo is a **time-boxed spike**, not a product yet: the question it
answers is "is Blood viable today for a small desktop app that talks to a
REST API and shows a timer UI?" The spike brief — probes P1–P7, target-host
tiers (vulcan/ares → apollo → CachyOS/Omarchy), timebox, and the reference
card formatting — lives in the homelab repo:
`docs/plans/todoro-bloodlang-spike.md`.

## Toolchain

Blood is pinned per-repo via mise (GitHub release backend — the same
`anomalyco/blood` release the official installer ships):

```sh
mise install          # installs the pinned Blood (see mise.toml)
mise exec -- blood --version
```

Currently pinned: **Blood 0.0.28**. Blood is early pre-alpha with no
backward-compatibility guarantee before 1.0; bump the pin deliberately
(`mise use github:anomalyco/blood@<version>`) and re-run
`blood rewrite --to <version>` (preview) on projects when migrating.

Hooks are lefthook with the shared `rms/estate-guards` remote config
(same setup as the other personal repos): `lefthook install` after clone.

## Run the slice

```sh
mise install                       # Blood 0.0.28 (pinned in mise.toml)
cd app
blood test                         # unit tests (counter/timer/Kan stub)
blood build --release app.todoro.main -o todoro
KAN_API_TOKEN=kan_… ./todoro       # or set it in ~/.config/izuru/config.txt
```

Config: `~/.config/izuru/config.txt` (`base_url`, `api_key`,
`work_secs`, `short_break_secs`, `long_break_secs`); created 0600.
`KAN_API_TOKEN` / `KAN_BASE_URL` env vars override the file when set.
Pomodoro log: `~/.config/izuru/todoro.db` (SQLite).

Layout: `app/kan.blood` (Kan client), `app/counter.blood` (title-counter
logic), `app/timer.blood` (session logic), `app/todoro.blood` (the UI app),
`app/probes/p1..p7.blood` (viability probes).
Findings: [`SPIKE_REPORT.md`](SPIKE_REPORT.md) (verdict: GO-WITH-CHANGES
for Tier-1 macOS personal use).
