# Verifying Contracts on Arc

A step-by-step guide to verifying your Foundry contracts on [ArcScan](https://testnet.arcscan.app), including the part that actually costs people time: getting the constructor arguments right.

> Written while verifying eight contracts on Arc Testnet — a factory, an AMM, a Pyth-settled contest, and a full UMA Optimistic Oracle stack. Every example below is a command that worked.

---

## Why bother

An unverified contract is a wall of hex. Nobody can read what it does, nobody can call it from the explorer, and any claim you make about it is unfalsifiable. If your project's pitch involves the word *trustless*, verification isn't optional — it's the part that makes the claim checkable.

It also takes about two minutes per contract once you know the shape of the command.

---

## Before you start

You need three things:

1. **Foundry installed**, and the source tree you deployed from. Verification recompiles your source and compares the bytecode, so it has to be the *same* source — same compiler version, same optimizer settings.
2. **The deployed address.**
3. **The constructor arguments you passed at deploy time.** Exactly. This is where most failures come from, and the rest of this guide is mostly about getting them right.

If `forge` isn't found in a fresh shell:

```bash
source ~/.bashrc
```

---

## Step 1 — The base command

ArcScan runs on Blockscout, so you point Foundry at the Blockscout verifier:

```bash
forge verify-contract \
  <ADDRESS> \
  <PATH>:<CONTRACT_NAME> \
  --verifier blockscout \
  --verifier-url https://testnet.arcscan.app/api \
  --chain-id 5042002
```

Four things to fill in:

| Placeholder | What it is |
|---|---|
| `<ADDRESS>` | the deployed contract address |
| `<PATH>` | path to the `.sol` file, relative to your project root |
| `<CONTRACT_NAME>` | the contract inside that file (a file can hold several) |
| `--chain-id` | `5042002` for Arc Testnet |

That's the whole command for a contract with **no constructor arguments**. Here's a real one:

```bash
forge verify-contract \
  0xe7566D1407E80F41B7f18D418B6Ce1ce97900925 \
  src/ReputationRegistry.sol:ReputationRegistry \
  --verifier blockscout \
  --verifier-url https://testnet.arcscan.app/api \
  --chain-id 5042002
```

---

## Step 2 — Find your constructor arguments

Most contracts do take arguments. Before you can encode them, you need to know what they are:

```bash
grep -n -A 8 "constructor" src/*.sol
```

You'll get something like:

```
src/DailyPredictions.sol:97:    constructor(address _usdc, address _pyth) {
src/SimpleAMM.sol:37:          constructor(address _token0, address _token1) {
src/ReputationRegistry.sol:28: constructor() {
```

Now you know the *types*. Next you need the *values you actually passed* — check your deploy script, or read them back off-chain:

```bash
# if the contract exposes them as public variables
cast call <ADDRESS> "usdc()(address)" --rpc-url https://rpc.testnet.arc.network
```

Reading them off-chain is the reliable move. Memory is not.

---

## Step 3 — Encode the arguments

Foundry wants them ABI-encoded. `cast abi-encode` does that, and you can inline it directly into the verify command:

```bash
--constructor-args $(cast abi-encode "constructor(address,address)" \
    0x3600000000000000000000000000000000000000 \
    0x2880aB155794e7179c9eE2e38200202908C17B43)
```

The signature inside the quotes must match the constructor's **types**, in order. Parameter names don't matter — only types and order.

### Patterns you'll hit

| Constructor | `cast abi-encode` signature |
|---|---|
| `constructor()` | *(omit `--constructor-args` entirely)* |
| `constructor(address a, address b)` | `"constructor(address,address)"` |
| `constructor(address a, uint64 b)` | `"constructor(address,uint64)"` |
| `constructor(string memory n, string memory s)` | `"constructor(string,string)"` |
| `constructor(FinderInterface f, IERC20 c, uint64 l)` | `"constructor(address,address,uint64)"` |
| `constructor(FixedPoint.Unsigned memory a, ...)` | `"constructor((uint256),(uint256),address)"` |

Two rules worth internalising:

**Interfaces and contract types encode as `address`.** A parameter typed `FinderInterface` or `IERC20` is just an address on the wire. Write `address`.

**Structs encode as tuples.** A struct wrapping a single `uint256` becomes `(uint256)`. Nested structs nest the parentheses. This is the one that stops people cold — see the Store example below.

---

## Step 4 — Run it

Put it together:

```bash
forge verify-contract \
  0xD636FC3dDae5F1E55881044A0DCD001dCD4E512C \
  src/DailyPredictions.sol:DailyPredictions \
  --verifier blockscout \
  --verifier-url https://testnet.arcscan.app/api \
  --chain-id 5042002 \
  --constructor-args $(cast abi-encode "constructor(address,address)" \
      0x3600000000000000000000000000000000000000 \
      0x2880aB155794e7179c9eE2e38200202908C17B43)
```

A successful submission looks like this:

```
Submitted contract for verification:
        Response: OK
        GUID: d636fc3ddae5f1e55881044a0dcd001dcd4e512c6a5e1092
        URL: https://testnet.arcscan.app/address/0xd636fc3d...
```

---

## Step 5 — Confirm it actually landed

`Response: OK` means *submitted*, not *verified*. Open the URL and look at the **Contract** tab. You should see your Solidity source and a green check. If you still see raw bytecode, it failed — see below.

---

## When it fails

Almost every failure is one of these five.

**Wrong constructor arguments.** The most common by far. The recompiled bytecode includes the encoded args, so a single wrong value breaks the match. Read the real values back off-chain with `cast call` instead of trusting your deploy notes.

**Wrong contract path or name.** `src/Foo.sol:Foo` — the part after the colon is the contract, not the file. If a file defines several contracts, you need the right one.

**Source doesn't match what you deployed.** If you edited the file after deploying, even whitespace inside a string, the bytecode differs. Verify from the exact commit you deployed from.

**Compiler or optimizer mismatch.** Foundry reads these from `foundry.toml`, so if you changed `solc` or `optimizer_runs` since deploying, it will recompile differently. Set them back, or pass `--compiler-version` explicitly.

**Struct arguments written as flat types.** `FixedPoint.Unsigned` is a struct, so it encodes as `(uint256)`, not `uint256`. Getting this wrong produces a valid-looking encoding that simply doesn't match.

---

## Contracts your factory deployed

You don't need to verify every market or token your factory spawns. Once one instance of a given bytecode is verified, Blockscout matches the others automatically. Verify one, and the rest follow.

If a particular instance doesn't pick it up, verify it directly — but remember its constructor args are whatever the *factory* passed, not what you typed.

---

## Real examples

Four shapes, all verified on Arc Testnet. Full walkthrough in [`examples.md`](examples.md).

```bash
# no arguments
src/ReputationRegistry.sol:ReputationRegistry

# two addresses
src/SimpleAMM.sol:SimpleAMM
  → "constructor(address,address)" USDC EURC

# address, address, uint64
OptimisticOracleV3.sol:OptimisticOracleV3
  → "constructor(address,address,uint64)" finder USDC 7200

# two single-field structs, then an address
Store.sol:Store
  → "constructor((uint256),(uint256),address)" "(0)" "(0)" 0x0000...0000
```

---

## A helper script

Typing that command eight times gets old. [`verify.sh`](verify.sh) wraps it:

```bash
./verify.sh 0xYourAddress src/Foo.sol:Foo "constructor(address,uint64)" 0xabc... 7200
```

It fills in the verifier, URL and chain id, encodes the arguments, and prints the command before running it so you can see what it's about to do.

---

## Arc Testnet reference

| Thing | Value |
|---|---|
| Explorer | `https://testnet.arcscan.app` |
| Verifier API | `https://testnet.arcscan.app/api` |
| Verifier type | `blockscout` |
| Chain ID | `5042002` |
| RPC | `https://rpc.testnet.arc.network` |
| USDC | `0x3600000000000000000000000000000000000000` |
| EURC | `0x89B50855Aa3bE2F677cD6303Cec089B5F319D72a` |

One more Arc-specific note, since it bites people one step earlier: `forge script` deploys to Arc need `--skip-simulation`. Nothing to do with verification, but if you're reading this you probably just hit it.

## License

MIT — copy, adapt, ship.
