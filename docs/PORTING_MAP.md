# Porting Map — Crystal-Kit ↔ crystal-kit-cobalt

File-by-file mapping of upstream sources and the changes applied in each direction.
Read this before modifying any file under `loader/` or `postex-loader/`.

**Verified upstreams (snapshot @ 2026-04-03):**

- `rasta-mouse/Crystal-Kit` (MIT) — base implementation for Cobalt Strike
- `nickswink/Crystal-Kit-Xenon` (MIT) — cross-C2 patch template for Mythic/Sliver (consulted as reference only)

---

## 1. Inventory and action per file

### `loader/` (main reflective loader — Use case A)

Every file is a **verbatim copy** of the same path in `rasta-mouse/Crystal-Kit/loader/`. No modifications.

| File | Action |
|---|---|
| `Makefile` | copy 1:1 |
| `loader.spec` | copy 1:1 |
| `local-loader.spec` | copy 1:1 |
| `pico.spec` | copy 1:1 |
| `src/loader.c` + `loader.h` | copy 1:1 |
| `src/services.c` | copy 1:1 |
| `src/hooks.c` | copy 1:1 |
| `src/spoof.c` + `spoof.h` | copy 1:1 |
| `src/mask.c` + `mask.h` | copy 1:1 |
| `src/cleanup.c` + `cleanup.h` | copy 1:1 |
| `src/cfg.c` + `cfg.h` | copy 1:1 |
| `src/pico.c` | copy 1:1 |
| `src/draugr.asm` | copy 1:1 |
| `src/memory.h`, `tcg.h` | copy 1:1 |

### `postex-loader/` (post-ex loader — Use case B)

All files are verbatim copies **except the two patched files** listed below.
This is the native CS variant — `$GMH`/`$GPA` smart pointer patching, no `dll_args` section.

| File | Action |
|---|---|
| `Makefile` | copy 1:1 |
| `loader.spec` | **CS version** (§2.1) |
| `pico.spec` | copy 1:1 |
| `src/loader.c` | **CS version** (§2.2) |
| `src/loader.h` | copy 1:1 |
| `src/services.c`, `hooks.c`, `spoof.c` + `.h`, `draugr.asm` | copy 1:1 |
| `src/cleanup.c` + `.h`, `cfg.c` + `.h`, `pico.c` | copy 1:1 |
| `src/hash.h` | copy 1:1 (ror13 constants) |
| `src/memory.h`, `tcg.h` | copy 1:1 |

### Root-level upstream files

| File | Action | Note |
|---|---|---|
| `crystalkit.cna` | **present** — `cobalt-glue/crystalkit.cna` | Aggressor Script with BEACON_RDLL_GENERATE + POSTEX_RDLL_GENERATE hooks |
| `crystalkit.yar` | not copied (optional) | YARA self-detection rule; can be regenerated with Crystal Palace `-g` flag |
| `libtcg.x64.zip` | kept in tree | binary dependency referenced as `../libtcg.x64.zip` by both spec files |

---

## 2. CS-native files in `postex-loader/`

### 2.1 `postex-loader/loader.spec`

The spec uses CS's `"strings"` resolve mode, which patches the real `GetModuleHandleA` and
`GetProcAddress` addresses (provided by CS as `$GMH` and `$GPA`) into the PICO at link time.
This is the original upstream Crystal-Kit approach.

```
x64:
    load "bin/loader.x64.o"
        make pic +gofirst +optimize +disco

    load "bin/services.x64.o"
        merge

    dfr "patch_resolve" "strings"
    mergelib "../libtcg.x64.zip"

    patch "get_module_handle" $GMH
    patch "get_proc_address"  $GPA

    load "bin/hooks.x64.o"
        merge
    ...
    generate $MASK 128
    push $DLL
        xor $MASK
        preplen
        link "dll"
    push $MASK
        preplen
        link "mask"

    run "pico.spec"
        link "pico"

    export
```

**No `%ARGFILE`/`dll_args` section.** CS post-ex DLL arguments are passed via the
`loader_arguments` pointer from the CS runtime (reason code `0x4` entrypoint call).

### 2.2 `postex-loader/src/loader.c`

The `go()` function ends with the original CS two-call pattern:

```c
    entry_point ( ( HINSTANCE ) dll_dst, DLL_PROCESS_ATTACH, NULL );
    entry_point ( ( HINSTANCE ) ( char * ) go, 0x4, loader_arguments );
```

**Not present (Sliver-specific additions that are NOT in this CS version):**
- `_DLLARGS_` section attribute and `dll_arguments` baked-args variable
- `.pdata` registration via `NTDLL$RtlAddFunctionTable` (needed for Go's goroutine stack walking)
- TLS callback walk before `DllMain` (needed for Go's CGO `_initterm`)
- `StartW()` export lookup loop (Sliver's explicit C2-loop entrypoint; Beacon uses `DllMain` + `0x4`)

---

## 3. Sliver fork diffs (for reference — NOT applied here)

This section documents the changes that were made in the Sliver fork
(`crystal-kit-sliver`, branch history) and have been **reverted** in this CS repo.

### Sliver `postex-loader/loader.spec` changes (reverted)

```diff
-    dfr "patch_resolve" "strings"
+    dfr "patch_resolve" "ror13"

-    # patch smart pointers in
-    patch "get_module_handle" $GMH
-    patch "get_proc_address"  $GPA

+    # DLL Args from File
+    load %ARGFILE
+        preplen
+        link "dll_args"
```

**Rationale (Sliver):** Sliver does not inject `$GMH`/`$GPA` at build time, so `strings` mode
cannot be used. `ror13` resolves all APIs at runtime. `%ARGFILE` bakes post-ex DLL args
into a `dll_args` section read by the loader via `GETRESOURCE`.

**Why reverted:** CS provides real `$GMH`/`$GPA` values via `POSTEX_RDLL_GENERATE`; `strings`
mode is the correct and simpler approach.

### Sliver `postex-loader/src/loader.c` additions (reverted)

1. `char _DLLARGS_ [ 0 ] __attribute__ ( ( section ( "dll_args" ) ) );` — runtime arg section
2. `dll_arguments = loader_arguments ? loader_arguments : baked_args;` — merged arg fallback
3. `.pdata` registration via `NTDLL$RtlAddFunctionTable` — for Go's `RtlLookupFunctionEntry`
4. TLS callback walk before `DllMain` — for Go's CRT `_initterm` (CGO static init)
5. `StartW()` export walk — Sliver's explicit beacon goroutine entry point
6. Commented-out reason-code `0x4` call — CS-specific, not needed for Sliver

---

## 4. CS concept mapping

| Cobalt Strike concept | Where it lives in CS | This repo |
|---|---|---|
| `BEACON_RDLL_GENERATE` Aggressor hook | CS Script Manager, fires on every Beacon generate | `cobalt-glue/crystalkit.cna` |
| `POSTEX_RDLL_GENERATE` Aggressor hook | CS Script Manager, fires on every post-ex DLL | `cobalt-glue/crystalkit.cna` |
| `$GMH` smart pointer (kernel32!GetModuleHandleA) | Injected by CS at build time | Patched into PICO via `patch "get_module_handle" $GMH` in loader.spec |
| `$GPA` smart pointer (kernel32!GetProcAddress) | Injected by CS at build time | Patched into PICO via `patch "get_proc_address" $GPA` in loader.spec |
| `$DLL` | Beacon/post-ex DLL passed by CS server | Positional argument to Crystal Palace `link` CLI |
| `$MASK` | XOR key generated by Crystal Palace | Identical — generated in `.spec` with `generate $MASK 128` |
| `DllMain` reason `0x4` | CS Beacon post-ex second call (`RDLL_GENERATE` callback) | `entry_point((HINSTANCE)(char*)go, 0x4, loader_arguments)` in `loader.c` |

---

## 5. Glue layer

The CS glue is a single Aggressor Script (`cobalt-glue/crystalkit.cna`) that:
- Hooks `BEACON_RDLL_GENERATE` → calls `loader/loader.spec` via the Crystal Palace `link` CLI
- Hooks `POSTEX_RDLL_GENERATE` → calls `postex-loader/loader.spec` with `$GMH`/`$GPA` forwarded

No DLL Extension, no Sliver Extension tarball, no custom stager required. CS handles
staging and delivery natively.

Shell scripts (`generate.sh`, `generate-implant.sh`, `postex.sh`) are retained as
testing utilities for verifying the build pipeline outside of a live CS session.

---

## 6. Attribution checklist (required by upstream licenses)

- `NOTICE.md` reproduces copyright notices for rasta-mouse (Crystal-Kit), TrustedSec
  (COFFLoader BOF compat — retained in NOTICE for historical reference),
  Raphael Mudge / AFF-WG (Crystal Palace), plus bundled iced (MIT) and JSON-java (CC0).
- Source files copied verbatim retain their original copyright headers where present.
