# Platform probes: Tier 2 (Windows) and Tier 3 (Linux arm64)

2026-12-31, Blood 0.0.28 via mise GitHub backend on both hosts.

## Tier 2 — apollo (Windows 10 x86-64)

- mise installs `blood-0.0.28-windows-x86_64.zip` cleanly;
  `blood --version` → `0.0.28 (#905363dd, store vintage #b6a0044a)`
  (per-platform build id differs from macOS arm64's `#43475fb3`).
- Prerequisite found the hard way: native test/run needs Clang 16+ and
  the Windows SDK/MSVC libs. Apollo had VS2022 BuildTools but no Clang;
  `scoop install llvm` (23.1.7) unblocked it. The compiler's error hint
  names the exact installs.
- `blood new hello && blood test && blood run` — all pass.
- Full app: clone + `mise install` + `blood test` → **18/18 native tests
  pass**; `blood build --release app.izuru.main` produces a working exe.
- GUI launch could not be verified headlessly (ssh session has no
  interactive desktop; process started but no window handle/screenshot
  obtainable). Windows UI remains "experimental" per upstream docs —
  treat Tier 2 as build/test-proven, UI-unverified.

## Tier 3 — mars (Omarchy, Asahi arm64)

- mise installs `blood-0.0.28-linux-arm64` cleanly (same build id as
  macOS arm64, `#43475fb3`); clang 21 present by default.
- `blood new hello && blood test && blood run` — all pass.
- UI stack NOT present: no wgpu-native found in the usual locations.
  Full Linux UI (P4-class) needs the documented stack (wgpu-native v29,
  Vulkan, Wayland/XCB dev packages) — not installed during this probe.

## Bottom line

Blood's toolchain story is genuinely cross-platform at the
language/test/build level (3 OSes, 2 arches, hello+full test suite green
on each). The gaps are around the edges: Windows needs a manual Clang
install step, Linux UI needs a heavy native stack, and display-bearing
verification still needs a local session per platform.
