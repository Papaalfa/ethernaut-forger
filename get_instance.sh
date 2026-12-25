#!/usr/bin/env bash
#
# Creates a fresh Ethernaut level instance and writes its address to .env as
# INSTANCE_ADDRESS. Uses an explicit --gas-limit because gas ESTIMATION is
# unreliable here: this tx deploys a contract, and both forge's local EVM and
# the RPC's eth_estimateGas disagree badly with what live Sepolia actually
# charges. Setting a generous explicit limit sidesteps the guesswork entirely
# (unused gas is refunded). See README.md "Gas gotcha".
#
# Requires in .env: RPC_URL. Signs with the Foundry keystore account "TestAccount"
# (prompts for its password), so no private key is needed in .env.
# Usage: ./get_instance.sh
set -euo pipefail

# --- config (Sepolia) ---
ETHERNAUT="${ETHERNAUT_ADDRESS:-0xa3e7317E591D5A0F1c605be1b3aC4D2ae56104d6}"  # Ethernaut core
LEVEL="${LEVEL_FACTORY_ADDRESS:-0xd3653C916C68d503d8A74E38956c8Be3252A0714}"  # Forger level/factory
GAS_LIMIT="${GAS_LIMIT:-12000000}"  # generous headroom; Forger createInstance just deploys an ERC20

# --- load secrets ---
if [ -f .env ]; then set -a; source .env; set +a; fi
: "${RPC_URL:?set RPC_URL in .env}"

# topic0 of LevelInstanceCreatedLog(address,address,address)
TOPIC0=$(cast keccak "LevelInstanceCreatedLog(address,address,address)")

echo "Creating instance for level $LEVEL via Ethernaut $ETHERNAUT ..."
receipt=$(cast send "$ETHERNAUT" "createLevelInstance(address)" "$LEVEL" \
  --rpc-url "$RPC_URL" --account TestAccount --gas-limit "$GAS_LIMIT" --json)

# instance address = topics[2] of the core's LevelInstanceCreatedLog event
core_lc=$(echo "$ETHERNAUT" | tr '[:upper:]' '[:lower:]')
topic2=$(echo "$receipt" | jq -r --arg core "$core_lc" --arg sig "$TOPIC0" '
  .logs[] | select((.address|ascii_downcase) == $core and .topics[0] == $sig) | .topics[2]')

if [ -z "${topic2:-}" ] || [ "$topic2" = "null" ]; then
  echo "ERROR: could not find LevelInstanceCreatedLog in the receipt." >&2
  echo "$receipt" | jq '.transactionHash, .status' >&2
  exit 1
fi

instance=$(cast parse-bytes32-address "$topic2")
echo "New instance: $instance"

# --- write INSTANCE_ADDRESS into .env (replace if present, else append) ---
touch .env
if grep -q '^INSTANCE_ADDRESS=' .env; then
  sed -i "s|^INSTANCE_ADDRESS=.*|INSTANCE_ADDRESS=$instance|" .env
else
  printf '\nINSTANCE_ADDRESS=%s\n' "$instance" >> .env
fi
echo "Wrote INSTANCE_ADDRESS=$instance to .env"
