# Worked examples

Four constructor shapes, all verified on Arc Testnet. Between them they cover
almost everything you'll run into.

---

## 1. No arguments

The simplest case — omit `--constructor-args` entirely.

```solidity
constructor() { ... }
```

```bash
forge verify-contract \
  0xe7566D1407E80F41B7f18D418B6Ce1ce97900925 \
  src/ReputationRegistry.sol:ReputationRegistry \
  --verifier blockscout \
  --verifier-url https://testnet.arcscan.app/api \
  --chain-id 5042002
```

---

## 2. Two addresses

The most common shape by far.

```solidity
constructor(address _token0, address _token1) { ... }
```

```bash
forge verify-contract \
  0xa8291c56f63287d4e881E4346662cb3195c23325 \
  src/SimpleAMM.sol:SimpleAMM \
  --verifier blockscout \
  --verifier-url https://testnet.arcscan.app/api \
  --chain-id 5042002 \
  --constructor-args $(cast abi-encode "constructor(address,address)" \
      0x3600000000000000000000000000000000000000 \
      0x89B50855Aa3bE2F677cD6303Cec089B5F319D72a)
```

---

## 3. Interface types and a uint

Note what happens to the types here. `FinderInterface` and `IERC20` are
contract types in Solidity, but on the wire they're just addresses — so the
signature you pass to `cast abi-encode` uses `address` for both.

```solidity
constructor(
    FinderInterface _finder,
    IERC20 _defaultCurrency,
    uint64 _defaultLiveness
) { ... }
```

```bash
forge verify-contract \
  0xB5Ef5d9EbCDef8245062DbBdEd18c6CF557ccE54 \
  lib/protocol/packages/core/contracts/optimistic-oracle-v3/implementation/OptimisticOracleV3.sol:OptimisticOracleV3 \
  --verifier blockscout \
  --verifier-url https://testnet.arcscan.app/api \
  --chain-id 5042002 \
  --constructor-args $(cast abi-encode "constructor(address,address,uint64)" \
      0x8913b54c0A22f23e450348e8911cb442c00BA35A \
      0x3600000000000000000000000000000000000000 \
      7200)
```

**Not sure what value you passed for `_defaultLiveness`?** Read it back rather
than guessing:

```bash
cast call 0xB5Ef5d9EbCDef8245062DbBdEd18c6CF557ccE54 \
  "defaultLiveness()(uint64)" \
  --rpc-url https://rpc.testnet.arc.network
```

---

## 4. Struct arguments

This is the one that stops people. `FixedPoint.Unsigned` is a struct wrapping
a single `uint256`, so it encodes as the tuple `(uint256)` — not `uint256`.

```solidity
constructor(
    FixedPoint.Unsigned memory _fixedOracleFeePerSecondPerPfc,
    FixedPoint.Unsigned memory _weeklyDelayFeePerSecondPerPfc,
    address _timerAddress
) { ... }
```

```bash
forge verify-contract \
  0xADD488f81f904438c176C99B9797C8392df6C5BB \
  lib/protocol/packages/core/contracts/data-verification-mechanism/implementation/Store.sol:Store \
  --verifier blockscout \
  --verifier-url https://testnet.arcscan.app/api \
  --chain-id 5042002 \
  --constructor-args $(cast abi-encode "constructor((uint256),(uint256),address)" \
      "(0)" "(0)" 0x0000000000000000000000000000000000000000)
```

Values for tuples are written in parentheses too: `"(0)"`.

Worth knowing: a struct holding one static field lays out identically to that
field on its own, so `"constructor(uint256,uint256,address)"` with `0 0 0x00…`
produces the same bytes here and also verifies. The tuple form is the one that
keeps working when the struct grows a second field, so prefer it.

---

## Reading arguments back off-chain

The most reliable way to recover what you actually deployed with. If the value
is stored in a public variable, just call it:

```bash
RPC=https://rpc.testnet.arc.network

cast call <ADDRESS> "usdc()(address)"     --rpc-url $RPC
cast call <ADDRESS> "pyth()(address)"     --rpc-url $RPC
cast call <ADDRESS> "owner()(address)"    --rpc-url $RPC
```

Deploy notes drift. The chain doesn't.
