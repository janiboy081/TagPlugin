#!/usr/bin/env bash
# Type check against the real Roblox API + unit/integration tests.
# Usage: tools/check.sh [path-filter-for-types] [test-filter]     Needs rojo, luau-lsp and lune in PATH.
cd "$(dirname "$0")/.." || exit 1
DEFS="${ROBLOX_DEFS:-tools/globalTypes.d.luau}"
if [ ! -f "$DEFS" ]; then
  curl -sSfL -o "$DEFS" https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/main/scripts/globalTypes.d.luau || exit 1
fi
MAP="$(mktemp)"
trap 'rm -f "$MAP"' EXIT
rojo sourcemap default.project.json -o "$MAP" >/dev/null || exit 1
OUT="$(luau-lsp analyze --sourcemap="$MAP" --definitions="$DEFS" --formatter=plain src 2>&1 | grep -E "${1:-.}" | grep -v '^\[')"
STATUS=0
if [ -n "$OUT" ]; then
  echo "$OUT"
  echo "$OUT" | grep -qE 'TypeError|SyntaxError' && STATUS=1
fi
[ $STATUS = 0 ] && echo "types ok"
lune run tests/run.luau ${2:+"$2"} || STATUS=1
exit $STATUS
