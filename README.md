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
