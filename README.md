# crystal-kit-cobalt

Crystal Palace evasion kit for [Cobalt Strike](https://www.cobaltstrike.com/) — a return to the original [Crystal-Kit](https://github.com/rasta-mouse/Crystal-Kit) C2 target, refactored from the Sliver port.

- **License:** MIT — Copyright (c) 2026 Simone Licitra
- **Target:** Windows x64 only (upstream constraint)

---

## What it does

Replaces Cobalt Strike's default reflective loader and post-ex execution path with [Crystal Palace](https://tradecraftgarden.org/) (Raphael Mudge, BSD). The result is a position-independent code (PICO) blob that bundles:

- `patch_resolve "strings"` with `$GMH`/`$GPA` smart-pointer patching (post-ex loader)
- `resolve "ror13"` hash-based API resolution (main Beacon loader)
- IAT hooks on `VirtualAlloc` / `VirtualProtect` / `VirtualFree` / `LoadLibraryA`
- Draugr call stack spoofing during callbacks
- XOR sleep mask over the embedded DLL
- libtcg-based runtime obfuscation

---

## Two use cases

### A — Beacon evasion (PRIMARY)

`crystalkit.cna` sets a `BEACON_RDLL_GENERATE` hook. CS calls this automatically every time it generates a Beacon — the raw Beacon DLL is intercepted, wrapped through Crystal Palace, and replaced with a PICO. No operator action needed.

```
CS generates Beacon DLL  →  BEACON_RDLL_GENERATE fires  →  loader/loader.spec
      →  Crystal Palace PICO  →  CS stages and delivers to target
```

### B — Post-ex evasion (SECONDARY)

`crystalkit.cna` also sets a `POSTEX_RDLL_GENERATE` hook. CS calls this before spawning every post-ex DLL (Mimikatz, credential tools, recon DLLs, etc.). The DLL is wrapped with Crystal Palace using the target's real `GetModuleHandleA` / `GetProcAddress` addresses (`$GMH` / `$GPA`) baked in at link time.

```
execute-assembly / DLLSPAWN  →  POSTEX_RDLL_GENERATE fires
      →  postex-loader/loader.spec  →  Crystal Palace PICO  →  injected by CS
```

---

## Repo layout

```
crystal-kit-cobalt/
├── loader/              ← Reflective loader sources (Use case A) — verbatim from Crystal-Kit
├── postex-loader/       ← Post-ex loader sources (Use case B) — CS-compatible (strings + $GMH/$GPA)
├── libtcg.x64.zip       ← Upstream binary dependency (kept in tree for build convenience)
└── cobalt-glue/         ← CS-specific build glue
    ├── crystalkit.cna           CS Aggressor Script — BEACON_RDLL_GENERATE + POSTEX_RDLL_GENERATE
    ├── generate.sh              Wrap a post-ex DLL → PICO manually (testing)
    ├── generate-implant.sh      Wrap a Beacon DLL  → PICO manually (testing)
    ├── bundle-implant.sh        Bundle PICO + Crystal Palace demo stager into drop.zip (legacy)
    ├── postex.sh                One-shot post-ex wrapper (testing)
    └── Makefile                 make objects / clean

docs/
├── PORTING_MAP.md       File-by-file mapping Crystal-Kit ↔ this repo + literal diffs
├── RUNBOOK.md           Step-by-step Kali → Windows lab procedure
└── TOOLCHAIN.md         Build prerequisites and pipeline details
```

---

## Quick start

### 1. Toolchain

```bash
sudo apt install -y mingw-w64 nasm openjdk-17-jdk make zip git curl
```

> Java must be 17 — Java 21+ breaks `crystalpalace.jar` with `NoSuchMethodError`.

### 2. Crystal Palace dist (BSD-3-Clause, Raphael Mudge)

```bash
mkdir -p external/crystalpalace
curl -fsSL https://tradecraftgarden.org/download/cpdist-latest.tgz \
   | tar -xz -C external/crystalpalace/
export CRYSTAL_PALACE_HOME=$(pwd)/external/crystalpalace/dist
```

### 3. Build loader objects

```bash
make -C crystal-kit-cobalt/loader all
make -C crystal-kit-cobalt/postex-loader all
```

### 4. Load the Aggressor Script in Cobalt Strike

In the CS client: **Script Manager → Load → `crystal-kit-cobalt/cobalt-glue/crystalkit.cna`**

The teamserver must have `CRYSTAL_PALACE_HOME` set before the script is loaded (the hook calls the `link` binary on the teamserver host).

Once loaded, you will see in the script console:

```
[crystalkit] Crystal Palace evasion kit loaded.
[crystalkit] BEACON_RDLL_GENERATE  → loader/loader.spec (ror13)
[crystalkit] POSTEX_RDLL_GENERATE  → postex-loader/loader.spec (strings + $GMH/$GPA)
```

From that point, all new Beacons and post-ex DLLs are automatically wrapped.

---

## Dependencies

| Dependency | License | How to obtain | Bundled? |
|---|---|---|---|
| Crystal Palace (`crystalpalace.jar`, `link`, etc.) | BSD-3-Clause, (c) 2025 Raphael Mudge / AFF-WG | `curl -O https://tradecraftgarden.org/download/cpdist-latest.tgz` | No (`.gitignore` excludes `external/`) |
| `libtcg.x64.zip` | Upstream binary, license unstated (likely QEMU TCG-derived) | Copied from upstream Crystal-Kit repo | Yes, kept in tree for build convenience |
| Cobalt Strike | Commercial | <https://www.cobaltstrike.com/> | No — runtime dependency only |
| MinGW-w64 + NASM | GPL-compatible | `apt install` or `brew install` | No |

This repository does NOT redistribute `crystalpalace.jar`. The build pipeline fetches it externally and references it via the `CRYSTAL_PALACE_HOME` environment variable.

---

## Attribution

See [`NOTICE.md`](NOTICE.md) for the full list of upstream copyrights and licenses. Brief summary:

- **rasta-mouse** — Crystal-Kit (MIT) — base reflective loader, postex loader, spec files
- **nickswink** — Crystal-Kit-Xenon (MIT) — cross-C2 patch template (consulted for porting reference)
- **Raphael Mudge / AFF-WG** — Crystal Palace (BSD-3-Clause) — linker and PIC tooling

---

## Disclaimer

Offensive security tooling intended for authorized red team engagements, lab research, and education. Use only in environments where you have written authorization. The author assumes no responsibility for misuse.
