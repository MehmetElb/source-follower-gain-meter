#!/bin/sh
# Runs every testbench with Icarus Verilog.  Usage: sh fpga/run_tests.sh
cd "$(dirname "$0")" || exit 1
out=$(mktemp -d) ; fail=0
for tb in tb/tb_*.v; do
    name=$(basename "$tb" .v)
    iverilog -g2005 -s "$name" -o "$out/$name" src/*.v "$tb" && vvp -n "$out/$name" > "$out/$name.log"
    passed=$(grep -c "   PASSED:" "$out/$name.log")
    if grep -q "ALL TESTS PASSED" "$out/$name.log"; then echo "PASS  $name  ($passed checks)"
    else echo "FAIL  $name"; fail=1; fi
done
rm -rf "$out"
exit $fail
