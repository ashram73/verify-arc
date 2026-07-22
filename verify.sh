#!/usr/bin/env bash
#
# verify.sh — verify a contract on Arc without retyping the boilerplate.
#
#   ./verify.sh <address> <path:Contract> [signature] [args...]
#
# Examples:
#
#   # no constructor arguments
#   ./verify.sh 0xe756... src/ReputationRegistry.sol:ReputationRegistry
#
#   # two addresses
#   ./verify.sh 0xa829... src/SimpleAMM.sol:SimpleAMM \
#       "constructor(address,address)" \
#       0x3600000000000000000000000000000000000000 \
#       0x89B50855Aa3bE2F677cD6303Cec089B5F319D72a
#
#   # struct arguments encode as tuples
#   ./verify.sh 0xADD4... path/Store.sol:Store \
#       "constructor((uint256),(uint256),address)" \
#       "(0)" "(0)" 0x0000000000000000000000000000000000000000

set -euo pipefail

VERIFIER_URL="${ARC_VERIFIER_URL:-https://testnet.arcscan.app/api}"
CHAIN_ID="${ARC_CHAIN_ID:-5042002}"
EXPLORER="${ARC_EXPLORER:-https://testnet.arcscan.app}"

if [ $# -lt 2 ]; then
  echo "usage: $0 <address> <path:Contract> [constructor-signature] [args...]" >&2
  exit 1
fi

ADDRESS="$1"; shift
TARGET="$1"; shift

CMD=(
  forge verify-contract
  "$ADDRESS"
  "$TARGET"
  --verifier blockscout
  --verifier-url "$VERIFIER_URL"
  --chain-id "$CHAIN_ID"
)

# Anything left is a constructor signature followed by its values.
if [ $# -gt 0 ]; then
  SIG="$1"; shift
  echo "Encoding: $SIG $*"
  ENCODED="$(cast abi-encode "$SIG" "$@")"
  echo "Encoded:  $ENCODED"
  echo
  CMD+=(--constructor-args "$ENCODED")
fi

# Show the command before running it — verification failures are almost always
# a wrong argument, and seeing it makes that obvious.
echo "Running:"
printf '  %q' "${CMD[@]}"
echo
echo

"${CMD[@]}"

echo
echo "Submitted. 'Response: OK' means submitted, not verified —"
echo "open the Contract tab and confirm the source is showing:"
echo "  $EXPLORER/address/$ADDRESS"
