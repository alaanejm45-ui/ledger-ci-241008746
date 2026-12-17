#!/usr/bin/env bash
failures=0

fail() {
  echo "[FAIL] $1"
  (( failures += 1 ))
}

check_structure() {
  local dir
  for dir in batches scripts tests/sample_batches; do
    [[ -d "$dir" ]] || fail "Missing directory: $dir"
  done
  [[ -f tests/expected_output.txt ]] || fail "Missing tests/expected_output.txt"
}

check_scripts() {
  local script first_line
  for script in scripts/*.sh; do
    first_line=$(head -n 1 "$script")
    if [[ "$first_line" != "#!/usr/bin/env bash" && "$first_line" != "#!/bin/bash" ]]; then
      fail "Bad shebang: $script"
    fi
    [[ -x "$script" ]] || fail "Not executable: $script"
    bash -n "$script" || fail "Syntax error: $script"
  done
}

check_secrets() {
  if grep -rnE --exclude="check_ledger.sh" 'CARD_NUMBER=|CVV=|SECRET_KEY=' batches/ scripts/; then
    fail "Secret found in batches/ or scripts/"
  fi
}

check_batches() {
  local file tx_id category status amount extra
  for file in batches/*.csv; do
    if [[ ! -s "$file" ]]; then
      fail "Empty or missing CSV: $file"
      continue
    fi
    while IFS=, read -r tx_id category status amount extra; do
      if [[ -z "$tx_id" || -z "$category" || -n "$extra" ]]; then
        fail "Bad columns in $file: $tx_id"
      fi
      [[ "$status" =~ ^(APPROVED|DECLINED|FLAGGED)$ ]] || fail "Bad status in $file: $tx_id ($status)"
      [[ "$amount" =~ ^[0-9]+$ ]] || fail "Bad amount in $file: $tx_id ($amount)"
    done < "$file"
  done
}

check_functional_test() {
  diff -u <(./scripts/generate_ledger.sh tests/sample_batches) tests/expected_output.txt || fail "Report does not match expected output"
}

check_structure
check_scripts
check_secrets
check_batches
check_functional_test

if (( failures == 0 )); then
  echo "RESULT: ALL CHECKS PASSED!"
  exit 0
else
  echo "RESULT: $failures CHECK(S) FAILED!" >&2
  exit 1
fi
