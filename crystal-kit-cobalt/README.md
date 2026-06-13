# crystal-kit-cobalt

Crystal Palace evasion kit for Cobalt Strike. Ported back from the Sliver fork (`crystal-kit-sliver`).

See the [top-level README](../README.md) for the overview, build instructions, and operational flow.

## Layout

| Directory | Contents |
|---|---|
| `loader/` | Reflective loader sources (Use case A, Beacon evasion). Verbatim copy of `loader/` from upstream Crystal-Kit. |
| `postex-loader/` | Post-ex loader sources (Use case B). CS-compatible: `dfr "patch_resolve" "strings"` + `$GMH`/`$GPA` smart-pointer patching. |
| `cobalt-glue/` | CS-specific build glue and Aggressor Script. |
| `cobalt-glue/crystalkit.cna` | Aggressor Script — `BEACON_RDLL_GENERATE` + `POSTEX_RDLL_GENERATE` hooks. Load in CS Script Manager. |
| `libtcg.x64.zip` | Upstream binary dependency. Kept in-tree so `loader.spec`'s `mergelib "../libtcg.x64.zip"` resolves without extra setup. |

## Build entry points

- `make -C loader all` — produce 8 `.o` files + 1 `.bin` under `loader/bin/`
- `make -C postex-loader all` — same for postex-loader
- Load `cobalt-glue/crystalkit.cna` in CS — hooks fire automatically from that point
- `cobalt-glue/generate-implant.sh --dll <beacon.dll>` — manual Beacon wrapping (testing)
- `cobalt-glue/generate.sh <dll> [--gmh 0x...] [--gpa 0x...]` — manual post-ex wrapping (testing)
- `cobalt-glue/postex.sh <dll>` — convenience wrapper: DLL → PICO + instructions
- `cobalt-glue/bundle-implant.sh <pico.bin>` — bundle PICO + Crystal Palace demo stager

## Key differences from the Sliver fork

| Item | Sliver fork | This repo (CS) |
|---|---|---|
| `postex-loader/loader.spec` | `dfr "patch_resolve" "ror13"` + `%ARGFILE dll_args` | `dfr "patch_resolve" "strings"` + `patch $GMH/$GPA` |
| `postex-loader/src/loader.c` | `_DLLARGS_` section; StartW(); .pdata + TLS registration | Original CS: `DllMain` + reason-code `0x4` entry_point |
| Glue layer | `extension.json` + DLL Extension wrapper | `crystalkit.cna` Aggressor Script |
| Removed | n/a | `stager/`, `wrapper/`, `crystal-exec/`, `pack-extension.sh`, `bundle-stager.sh` |

## Required environment

```bash
export CRYSTAL_PALACE_HOME=/path/to/external/crystalpalace/dist
```

## Detailed documentation

- License: [`../LICENSE`](../LICENSE) — MIT, © 2026 Simone Licitra
- Upstream attributions: [`../NOTICE.md`](../NOTICE.md)
- Porting history: [`../docs/PORTING_MAP.md`](../docs/PORTING_MAP.md)
