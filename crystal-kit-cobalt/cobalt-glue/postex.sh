#!/usr/bin/env bash
#
# postex.sh — one-shot post-ex wrapper: DLL → PICO
#
# Usage:
#   ./postex.sh <dll> [--gmh 0xhex] [--gpa 0xhex]
#
#   Wraps the DLL through Crystal Palace into a named PICO, then prints the
#   Cobalt Strike operator instructions.
#
#   --gmh and --gpa are the real addresses from the target process (provided
#   automatically by crystalkit.cna in normal CS use).  For local testing only,
#   pass dummy values: --gmh 0x1 --gpa 0x1
#
# Required: CRYSTAL_PALACE_HOME in env OR set in cobalt-glue/.crystalenv

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
[[ -f "$SCRIPT_DIR/.crystalenv" ]] && source "$SCRIPT_DIR/.crystalenv"

INPUT_DLL="${1:?Usage: postex.sh <dll> [--gmh 0xhex] [--gpa 0xhex]}"
shift

GMH=""
GPA=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --gmh) GMH="$2"; shift 2;;
        --gpa) GPA="$2"; shift 2;;
        *) echo "error: unknown option: $1" >&2; exit 2;;
    esac
done

BASENAME="$(basename "$INPUT_DLL" .dll)"
OUTPUT="$SCRIPT_DIR/build/${BASENAME}.pico.bin"

GMH_ARGS=()
GPA_ARGS=()
[[ -n "$GMH" ]] && GMH_ARGS=( "--gmh" "$GMH" )
[[ -n "$GPA" ]] && GPA_ARGS=( "--gpa" "$GPA" )

"$SCRIPT_DIR/generate.sh" "$INPUT_DLL" "${GMH_ARGS[@]+"${GMH_ARGS[@]}"}" "${GPA_ARGS[@]+"${GPA_ARGS[@]}"}" "$OUTPUT"

echo ""
echo "══════════════════════════════════════════════════════════"
echo "[+] PICO: $OUTPUT"
echo ""
echo "    In normal CS use, crystalkit.cna wraps post-ex DLLs"
echo "    automatically via POSTEX_RDLL_GENERATE — this script"
echo "    is only needed for pre-built or manually delivered PICOs."
echo ""
echo "    To run this PICO on a Beacon session, inject it as"
echo "    shellcode (VirtualAlloc RW → VirtualProtect RX → thread)."
echo "══════════════════════════════════════════════════════════"
