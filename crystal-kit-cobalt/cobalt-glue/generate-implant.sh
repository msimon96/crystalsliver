#!/usr/bin/env bash
#
# generate-implant.sh — wrap a Beacon DLL through Crystal Palace's main
# loader. Produces a hardened PICO for the Beacon reflective loader.
#
# In normal Cobalt Strike use, crystalkit.cna handles this automatically via
# the BEACON_RDLL_GENERATE hook. Use this script for local build testing or
# when you need a pre-built PICO for manual delivery.
#
# The main loader/loader.spec uses  dfr "resolve" "ror13"  — no $GMH or $GPA
# needed. The PICO resolves all Win32 APIs at runtime via ror13 hashing.
#
# Required env:
#   CRYSTAL_PALACE_HOME  Crystal Palace dist/ dir (with crystalpalace.jar + link)
#
# Usage:
#   ./generate-implant.sh --dll <path-to-dll> [output.bin]
#
# Verified CLI:
#   ./link <loader.spec> <file.dll|file.o> <out.bin>

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
[[ -f "$SCRIPT_DIR/.crystalenv" ]] && source "$SCRIPT_DIR/.crystalenv"

: "${CRYSTAL_PALACE_HOME:?Set CRYSTAL_PALACE_HOME or create cobalt-glue/.crystalenv with CRYSTAL_PALACE_HOME=<path>}"

usage() {
    cat <<EOF
Usage:
  $0 --dll <path-to-beacon.dll> [output.bin]
EOF
    exit 2
}

DLL_ARG=""
OUTPUT="./build/crystal-beacon.x64.bin"

if [[ $# -lt 2 ]]; then usage; fi

case "$1" in
    --dll) DLL_ARG="$2";;
    *) usage;;
esac

[[ $# -ge 3 ]] && OUTPUT="$3"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LOADER_DIR="$REPO_ROOT/loader"
BUILD_DIR="$(dirname "$OUTPUT")"
mkdir -p "$BUILD_DIR"

OUTPUT="$(cd "$BUILD_DIR" && pwd)/$(basename "$OUTPUT")"
BEACON_DLL="$(cd "$(dirname "$DLL_ARG")" && pwd)/$(basename "$DLL_ARG")"

if [[ ! -f "$BEACON_DLL" ]]; then
    echo "error: DLL not found: $DLL_ARG" >&2
    exit 2
fi

if [[ ! -x "$CRYSTAL_PALACE_HOME/link" ]]; then
    echo "error: 'link' wrapper not executable at $CRYSTAL_PALACE_HOME/link" >&2
    exit 2
fi

if [[ ! -f "$REPO_ROOT/libtcg.x64.zip" ]]; then
    echo "error: libtcg.x64.zip missing at $REPO_ROOT/libtcg.x64.zip" >&2
    exit 2
fi

echo "[*] Using Beacon DLL: $BEACON_DLL"
echo "[*] Building loader objects"
make -C "$LOADER_DIR" all

echo "[*] Running Crystal Palace linker on loader/loader.spec"
cd "$LOADER_DIR"
"$CRYSTAL_PALACE_HOME/link" \
    loader.spec \
    "$BEACON_DLL" \
    "$OUTPUT"

echo "[+] Crystal-wrapped Beacon PICO at: $OUTPUT"
echo "[i] In production, crystalkit.cna wraps Beacons automatically"
echo "    via BEACON_RDLL_GENERATE — no manual invocation needed."
echo "[i] For manual delivery (without CS staging), pair this PICO"
echo "    with a custom loader that does VirtualAlloc(RW)+memcpy+VirtualProtect(RX)+CreateThread."
