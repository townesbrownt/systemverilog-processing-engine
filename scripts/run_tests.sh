#!/usr/bin/env bash
# Run every test in tests/ against the RTL with Icarus Verilog.
#   scripts/run_tests.sh            # all tests
#   scripts/run_tests.sh course     # only tests whose name contains "course"
set -euo pipefail
cd "$(dirname "$0")/.."

python3 model/gen_tests.py tests >/dev/null
mkdir -p build
iverilog -g2012 -I rtl -o build/sim -s tb_program \
  tb/tb_program.sv rtl/Instruct.sv rtl/MainMem.sv rtl/Execution.sv \
  rtl/IntegerAlu.sv rtl/MatrixAlu.sv 2> build/compile.log || {
  cat build/compile.log; exit 1; }

pass=0; fail=0; failed=()
for t in tests/*${1:-}*/; do
  t=${t%/}
  out=$(timeout 60 vvp -n build/sim +TEST="$t" 2>&1 | grep -E "TEST (PASS|FAIL)|^  (mem|reg)|want" || true)
  if grep -q "TEST PASS" <<<"$out"; then pass=$((pass+1)); else
    fail=$((fail+1)); failed+=("$(basename "$t")")
    [ -n "${VERBOSE:-}" ] && echo "$out"
  fi
done
echo "passed $pass / $((pass+fail))"
for f in "${failed[@]:-}"; do [ -n "$f" ] && echo "  FAIL $f"; done
[ "$fail" -eq 0 ]
