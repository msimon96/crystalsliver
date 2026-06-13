#!/usr/bin/env bash
#
# generate.sh — wrap a post-ex DLL through Crystal Palace into a PICO .bin
#
# In normal Cobalt Strike use, crystalkit.cna handles this automatically via
# the POSTEX_RDLL_GENERATE hook (CS provides real $GMH and $GPA values).
# Use this script for local build testing or pre-built PICO generation.
#
# Required env:
#   CRYSTAL_PALACE_HOME  directory containing crystalpalace.jar AND the 'link' wrapper
#
# Usage:
#   ./generate.sh <input.dll> [--gmh 0xhex] [--gpa 0xhex] [output.bin]
#
#   --gmh and --gpa are the GetModuleHandleA and GetProcAddress addresses in the
#   target process, as provided by CS in the POSTEX_RDLL_GENERATE hook.
#   For local testing only, dummy hex values can be used (PICO will not run
#   correctly at runtime without real addresses).
#
# Verified CLI:
#   ./link <loader.spec> <file.dll|file.o> <out.bin> [$KEY=value ...]

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
[[ -f "$SCRIPT_DIR/.crystalenv" ]] && source "$SCRIPT_DIR/.crystalenv"

: "${CRYSTAL_PALACE_HOME:?Set CRYSTAL_PALACE_HOME or create cobalt-glue/.crystalenv with CRYSTAL_PALACE_HOME=<path>}"

INPUT_DLL=""
GMH=""
GPA=""
OUTPUT=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --gmh) GMH="$2"; shift 2;;
        --gpa) GPA="$2"; shift 2;;
        -*)    echo "error: unknown option: $1" >&2; exit 2;;
        *)
            if [[ -z "$INPUT_DLL" ]]; then INPUT_DLL="$1"
            elif [[ -z "$OUTPUT" ]]; then OUTPUT="$1"
            else echo "error: unexpected argument: $1" >&2; exit 2
            fi
            shift;;
    esac
done

if [[ -z "$INPUT_DLL" ]]; then
    echo "Usage: generate.sh <input.dll> [--gmh 0xhex] [--gpa 0xhex] [output.bin]" >&2
    exit 2
fi

OUTPUT="${OUTPUT:-./build/$(basename "$INPUT_DLL" .dll).pico.bin}"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
POSTEX_DIR="$REPO_ROOT/postex-loader"
BUILD_DIR="$(dirname "$OUTPUT")"

mkdir -p "$BUILD_DIR"

OUTPUT="$(cd "$BUILD_DIR" && pwd)/$(basename "$OUTPUT")"
INPUT_DLL_ABS="$(cd "$(dirname "$INPUT_DLL")" && pwd)/$(basename "$INPUT_DLL")"

if [[ ! -f "$INPUT_DLL_ABS" ]]; then
    echo "error: input DLL not found: $INPUT_DLL" >&2
    exit 2
fi

if [[ ! -x "$CRYSTAL_PALACE_HOME/link" ]]; then
    echo "error: 'link' wrapper not found or not executable at $CRYSTAL_PALACE_HOME/link" >&2
    exit 2
fi

if [[ ! -f "$REPO_ROOT/libtcg.x64.zip" ]]; then
    echo "error: libtcg.x64.zip missing at $REPO_ROOT/libtcg.x64.zip" >&2
    echo "       Copy it from the upstream Crystal-Kit repo. See docs/TOOLCHAIN.md." >&2
    exit 2
fi

if [[ -z "$GMH" || -z "$GPA" ]]; then
    echo "[!] Warning: --gmh and --gpa not provided."
    echo "    postex-loader/loader.spec uses 'strings' mode and patches real"
    echo "    GetModuleHandleA / GetProcAddress addresses at link time."
    echo "    In production, crystalkit.cna provides these automatically."
    echo "    For a local smoke test, pass dummy values: --gmh 0x1 --gpa 0x1"
    echo ""
fi

EXTRA_ARGS=()
[[ -n "$GMH" ]] && EXTRA_ARGS+=( "\$GMH=$GMH" )
[[ -n "$GPA" ]] && EXTRA_ARGS+=( "\$GPA=$GPA" )

echo "[*] Building postex-loader objects"
make -C "$POSTEX_DIR" all

echo "[*] Running Crystal Palace linker on postex-loader/loader.spec"
cd "$POSTEX_DIR"
"$CRYSTAL_PALACE_HOME/link" \
    loader.spec \
    "$INPUT_DLL_ABS" \
    "$OUTPUT" \
    "${EXTRA_ARGS[@]+"${EXTRA_ARGS[@]}"}"

echo "[+] Crystal-wrapped post-ex PICO at: $OUTPUT"
echo "[i] In production, crystalkit.cna wraps post-ex DLLs automatically"
echo "    via POSTEX_RDLL_GENERATE — no manual invocation needed."
