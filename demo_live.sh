#!/usr/bin/env bash
# Live demos with real transactions on a LOCAL Anvil node.
# Terminal 1:  anvil --order fees
# Terminal 2:  ./demo_live.sh [Reentrancy | AccessControl | TxOrigin | SignatureReplay | FrontRunning | DoS | All]
#              (no name = FrontRunning)
# Each demo deploys its own contracts, so it can be repeated without restarting Anvil.
# The keys below are Anvil's PUBLIC test keys (fake funds). Never use them elsewhere.
set -e
DEMO=${1:-FrontRunning}
RPC=http://127.0.0.1:8545
export ETH_RPC_URL=$RPC
[ "$(cast chain-id --rpc-url $RPC 2>/dev/null)" = "31337" ] || { echo "Start a local Anvil first: anvil --order fees"; exit 1; }
cast rpc evm_setAutomine true --rpc-url $RPC >/dev/null # in case an earlier demo was interrupted
DEPLOYER=0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80
ALICE=0x59c6995e998f97a5a0044966f0945389dc9e86dae88c7a8412f4603b6b78690d
MALLORY=0x5de4111afa1a4b94908f83103eb1f1706367c2e68ca870fc3fb9a804cdab365a
ALICE_ADDR=$(cast wallet address --private-key $ALICE)
MALLORY_ADDR=$(cast wallet address --private-key $MALLORY)
ATTACKERS=src/attackers/Attackers.sol

# ---------- helpers ----------
# deploy <file:contract> <private key> [forge create options...]  -> prints the address
deploy() {
  local contract=$1 key=$2 out
  shift 2
  out=$(forge create "$contract" --rpc-url $RPC --private-key "$key" --broadcast "$@" 2>&1) \
    || { echo "$out" >&2; return 1; }
  echo "$out" | awk '/Deployed to/{print $3}'
}

# try <private key> <cast send arguments...>  -> prints "accepted" or "REFUSED (reason)"
try() {
  local key=$1 out
  shift
  if out=$(cast send "$@" --private-key "$key" --rpc-url $RPC 2>&1); then
    echo "accepted"
  else
    case $out in
      *0x118cdaa7* | *OwnableUnauthorizedAccount*) echo "REFUSED (OwnableUnauthorizedAccount)" ;;
      *0xe2517d3f* | *AccessControlUnauthorizedAccount*) echo "REFUSED (AccessControlUnauthorizedAccount)" ;;
      *"execution reverted: "*) echo "REFUSED ($(echo "$out" | sed -n 's/.*execution reverted: \([^,"]*\).*/\1/p' | head -n 1))" ;;
      *) echo "ERROR: $out" ;;
    esac
  fi
}

# eth <address>  -> balance in whole ETH
eth() { cast balance "$1" --ether --rpc-url $RPC | sed 's/\.0*$//'; }

# expect <what> <actual> <expected>  -> stops the demo if the result is not the announced one
expect() {
  [ "$2" = "$3" ] || { echo "UNEXPECTED RESULT for $1: got '$2', expected '$3'"; exit 1; }
}

before() { echo; echo "=== $DEMO: 1) BEFORE FIX ($1) ==="; }
after() { echo; echo "=== $DEMO: 2) AFTER FIX ($1) ==="; }

# ---------- demos ----------
Reentrancy() {
  local vault attacker r
  before VulnerableVault
  vault=$(deploy src/vulnerable/VulnerableVault.sol:VulnerableVault $DEPLOYER)
  r=$(try $ALICE "$vault" "deposit()" --value 10ether); expect "Alice's deposit" "$r" accepted
  attacker=$(deploy $ATTACKERS:ReentrancyAttacker $MALLORY --constructor-args "$vault")
  echo "Alice deposited 10 ETH. Mallory attacks with 1 ETH..."
  r=$(try $MALLORY "$attacker" "attack()" --value 1ether)
  echo "Attack: $r | vault: $(eth "$vault") ETH | attacker contract: $(eth "$attacker") ETH"
  expect "the attack" "$r" accepted; expect "the vault balance" "$(eth "$vault")" 0
  echo "=> Mallory withdrew again and again before the balance was updated: Alice's 10 ETH are gone."

  after FixedVault
  vault=$(deploy src/fixed/FixedVault.sol:FixedVault $DEPLOYER)
  r=$(try $ALICE "$vault" "deposit()" --value 10ether); expect "Alice's deposit" "$r" accepted
  attacker=$(deploy $ATTACKERS:ReentrancyAttacker $MALLORY --constructor-args "$vault")
  r=$(try $MALLORY "$attacker" "attack()" --value 1ether)
  echo "Same attack: $r | vault: $(eth "$vault") ETH | attacker contract: $(eth "$attacker") ETH"
  expect "the attack" "$r" "REFUSED (transfer failed)"; expect "the vault balance" "$(eth "$vault")" 10
  r=$(try $ALICE "$vault" "withdraw()")
  echo "Alice withdraws the 10 ETH: $r"; expect "Alice's withdrawal" "$r" accepted
  echo "=> The balance is updated first and nonReentrant locks the function."
}

AccessControl() {
  local config r
  before VulnerableConfig
  config=$(deploy src/vulnerable/VulnerableConfig.sol:VulnerableConfig $DEPLOYER --constructor-args "$ALICE_ADDR")
  echo "Treasury: Alice, fee: $(cast call "$config" "feeBps()(uint256)") basis points. Mallory has no role..."
  r=$(try $MALLORY "$config" "setTreasury(address)" "$MALLORY_ADDR"); echo "Mallory redirects the treasury: $r"
  expect "setTreasury" "$r" accepted
  r=$(try $MALLORY "$config" "setFee(uint256)" 10000); echo "Mallory sets the fee to 100 %: $r"
  expect "setFee" "$r" accepted
  expect "the treasury" "$(cast call "$config" "treasury()(address)")" "$MALLORY_ADDR"
  echo "=> Anyone can change critical parameters: the treasury is now Mallory."

  after FixedConfig
  config=$(deploy src/fixed/FixedConfig.sol:FixedConfig $DEPLOYER --constructor-args "$ALICE_ADDR" "$ALICE_ADDR")
  r=$(try $MALLORY "$config" "setTreasury(address)" "$MALLORY_ADDR"); echo "Mallory redirects the treasury: $r"
  expect "setTreasury" "$r" "REFUSED (AccessControlUnauthorizedAccount)"
  r=$(try $MALLORY "$config" "setFee(uint256)" 10000); echo "Mallory sets the fee to 100 %: $r"
  expect "setFee" "$r" "REFUSED (AccessControlUnauthorizedAccount)"
  expect "the treasury" "$(cast call "$config" "treasury()(address)")" "$ALICE_ADDR"
  r=$(try $ALICE "$config" "setFee(uint256)" 200); echo "Alice (has the role) sets the fee to 2 %: $r"
  expect "Alice's change" "$r" accepted
  echo "=> Only accounts with the right role can change the parameters."
}

TxOrigin() {
  local wallet trap_contract r
  before VulnerableWallet
  wallet=$(deploy src/vulnerable/VulnerableWallet.sol:VulnerableWallet $ALICE --value 5ether)
  trap_contract=$(deploy $ATTACKERS:PhishingAttacker $MALLORY --constructor-args "$wallet")
  echo "Alice owns a wallet with $(eth "$wallet") ETH and calls Mallory's fake airdrop..."
  r=$(try $ALICE "$trap_contract" "claimAirdrop()")
  echo "claimAirdrop: $r | Alice's wallet: $(eth "$wallet") ETH"
  expect "the airdrop call" "$r" accepted; expect "the wallet balance" "$(eth "$wallet")" 0
  echo "=> tx.origin is still Alice, so the wallet obeyed Mallory's contract."

  after FixedWallet
  wallet=$(deploy src/fixed/FixedWallet.sol:FixedWallet $ALICE --value 5ether)
  trap_contract=$(deploy $ATTACKERS:PhishingAttacker $MALLORY --constructor-args "$wallet")
  r=$(try $ALICE "$trap_contract" "claimAirdrop()")
  echo "Same trap: $r | Alice's wallet: $(eth "$wallet") ETH"
  expect "the airdrop call" "$r" "REFUSED (OwnableUnauthorizedAccount)"; expect "the wallet balance" "$(eth "$wallet")" 5
  echo "=> msg.sender is Mallory's contract, not Alice: onlyOwner refuses."
}

SignatureReplay() {
  local signer vault hash sig deadline amount=1000000000000000000 i r
  signer=$(cast wallet address --private-key $DEPLOYER)
  before VulnerableSigVault
  vault=$(deploy src/vulnerable/VulnerableSigVault.sol:VulnerableSigVault $DEPLOYER --value 3ether --constructor-args "$signer")
  hash=$(cast keccak "$(cast concat-hex "$MALLORY_ADDR" "$(cast to-uint256 $amount)")")
  sig=$(cast wallet sign --private-key $DEPLOYER "$hash")
  echo "The vault holds $(eth "$vault") ETH. The signer authorises ONE payment of 1 ETH to Mallory..."
  for i in 1 2 3; do
    r=$(try $MALLORY "$vault" "claim(address,uint256,bytes)" "$MALLORY_ADDR" $amount "$sig")
    echo "Claim $i with the same signature: $r | vault: $(eth "$vault") ETH"
    expect "claim $i" "$r" accepted
  done
  expect "the vault balance" "$(eth "$vault")" 0
  echo "=> One signature emptied the vault."

  after FixedSigVault
  vault=$(deploy src/fixed/FixedSigVault.sol:FixedSigVault $DEPLOYER --value 3ether --constructor-args "$signer")
  deadline=$(($(cast block latest --field timestamp) + 3600))
  hash=$(cast call "$vault" "hashClaim(address,uint256,uint256,uint256)(bytes32)" "$MALLORY_ADDR" $amount 0 $deadline)
  sig=$(cast wallet sign --no-hash --private-key $DEPLOYER "$hash")
  r=$(try $MALLORY "$vault" "claim(address,uint256,uint256,bytes)" "$MALLORY_ADDR" $amount $deadline "$sig")
  echo "Claim 1 (legitimate): $r | vault: $(eth "$vault") ETH"; expect "claim 1" "$r" accepted
  r=$(try $MALLORY "$vault" "claim(address,uint256,uint256,bytes)" "$MALLORY_ADDR" $amount $deadline "$sig")
  echo "Claim 2 with the same signature: $r | vault: $(eth "$vault") ETH"
  expect "claim 2" "$r" "REFUSED (bad signature)"; expect "the vault balance" "$(eth "$vault")" 2
  echo "=> The nonce was used by claim 1, so the signature is no longer valid."
}

DoS() {
  local auction attacker r
  before VulnerableAuction
  auction=$(deploy src/vulnerable/VulnerableAuction.sol:VulnerableAuction $DEPLOYER)
  attacker=$(deploy $ATTACKERS:DosAttacker $MALLORY)
  r=$(try $MALLORY "$attacker" "attack(address)" "$auction" --value 1ether); expect "Mallory's bid" "$r" accepted
  echo "Mallory bids 1 ETH from a contract that rejects refunds. Alice bids 50 ETH..."
  r=$(try $ALICE "$auction" "bid()" --value 50ether); echo "Alice's bid: $r"
  expect "Alice's bid" "$r" "REFUSED (refund failed)"
  expect "the highest bidder" "$(cast call "$auction" "highestBidder()(address)")" "$attacker"
  echo "=> Nobody can outbid Mallory: the auction is blocked at 1 ETH."

  after FixedAuction
  auction=$(deploy src/fixed/FixedAuction.sol:FixedAuction $DEPLOYER)
  attacker=$(deploy $ATTACKERS:DosAttacker $MALLORY)
  r=$(try $MALLORY "$attacker" "attack(address)" "$auction" --value 1ether); expect "Mallory's bid" "$r" accepted
  r=$(try $ALICE "$auction" "bid()" --value 2ether); echo "Same trap, Alice bids 2 ETH: $r"
  expect "Alice's bid" "$r" accepted
  expect "the highest bidder" "$(cast call "$auction" "highestBidder()(address)")" "$ALICE_ADDR"
  echo "=> Refunds are stored and withdrawn by each bidder, so only Mallory's own refund is stuck."
}

FrontRunning() {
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
}

case $DEMO in
  Reentrancy | AccessControl | TxOrigin | SignatureReplay | FrontRunning | DoS) $DEMO ;;
  All)
    for DEMO in Reentrancy AccessControl TxOrigin SignatureReplay FrontRunning DoS; do
      if [ $DEMO = FrontRunning ]; then before VulnerablePuzzle; fi
      $DEMO
    done
    ;;
  *) echo "Unknown demo: $DEMO (Reentrancy, AccessControl, TxOrigin, SignatureReplay, FrontRunning, DoS, All)"; exit 1 ;;
esac
