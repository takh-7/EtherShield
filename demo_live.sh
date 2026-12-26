#!/usr/bin/env bash
# Live front-running demo with a real mempool on a LOCAL Anvil node.
# Terminal 1:  anvil --order fees
# Terminal 2:  ./demo_live.sh
# The keys below are Anvil's PUBLIC test keys (fake funds). Never use them elsewhere.
set -e
RPC=http://127.0.0.1:8545
[ "$(cast chain-id --rpc-url $RPC)" = "31337" ] || { echo "local Anvil only"; exit 1; }
DEPLOYER=0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80
ALICE=0x59c6995e998f97a5a0044966f0945389dc9e86dae88c7a8412f4603b6b78690d
MALLORY=0x5de4111afa1a4b94908f83103eb1f1706367c2e68ca870fc3fb9a804cdab365a

HASH=$(cast keccak "ethershield")
PUZZLE=$(forge create src/vulnerable/VulnerablePuzzle.sol:VulnerablePuzzle --rpc-url $RPC \
  --private-key $DEPLOYER --broadcast --value 3ether --constructor-args $HASH | awk '/Deployed to/{print $3}')
echo "Puzzle: $PUZZLE"

cast rpc evm_setAutomine false --rpc-url $RPC >/dev/null
A=$(cast send $PUZZLE "solve(string)" ethershield --private-key $ALICE --rpc-url $RPC \
  --gas-limit 200000 --priority-gas-price 1gwei --gas-price 10gwei --async)
M=$(cast send $PUZZLE "solve(string)" ethershield --private-key $MALLORY --rpc-url $RPC \
  --gas-limit 200000 --priority-gas-price 5gwei --gas-price 20gwei --async)
echo "Alice sent first (tip 1 gwei), Mallory second (tip 5 gwei). Mining one block..."
cast rpc evm_mine --rpc-url $RPC >/dev/null
cast rpc evm_setAutomine true --rpc-url $RPC >/dev/null

echo "Alice:   status=$(cast receipt $A status --rpc-url $RPC) index=$(cast receipt $A transactionIndex --rpc-url $RPC)"
echo "Mallory: status=$(cast receipt $M status --rpc-url $RPC) index=$(cast receipt $M transactionIndex --rpc-url $RPC)"
