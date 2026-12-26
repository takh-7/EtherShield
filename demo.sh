#!/usr/bin/env bash
# Usage: ./demo.sh Reentrancy | AccessControl | TxOrigin | SignatureReplay | FrontRunning | DoS
set -e
V=${1:?vulnerability name}
echo "=== 1) BEFORE FIX: the attack succeeds ==="
forge test --match-test "test_Exploit_$V" -vvv
echo "=== 2) AFTER FIX: the attack is blocked ==="
forge test --match-test "test_Fixed_$V" -vvv
