# Ethernaut — Forger

**Status: SOLVED ✅**

Level: https://ethernaut.openzeppelin.com/level/0xd3653C916C68d503d8A74E38956c8Be3252A0714

Level 40 (index 39, 0-based in Ethernaut's deploy map) · difficulty 5 · author Draiakoo

## Description

This is the Forger, the token printer your mom warned you about.

This ERC-20 hands out mint passes signed by the owner... or so they say.

One golden signature already exists, good for 100 shiny tokens.

The team insists the pass is single-use and perfectly safe.

Your goal? Making the total supply greater than 100 tokens.

Get creative, stay sharp, and may your forgeries be legendary.

## The vulnerability (one paragraph)

`Forger` mints tokens to anyone who presents an owner-signed message, and enforces
"single-use" with `signatureUsed[keccak256(signature)]` — a guard keyed on the raw
**signature bytes**. But a single ECDSA `(r, s, v)` has *two* byte encodings that
`ECDSA.recover` (OZ v4.6.0) accepts: the standard 65-byte `r‖s‖v` and the 64-byte
[EIP-2098](https://eips.ethereum.org/EIPS/eip-2098) compact `r‖vs`. Both recover to the
same `owner` over the same message, but their `keccak256` differ — so the guard treats
them as two different signatures. Redeem the pre-shipped signature once in each encoding
and `totalSupply` reaches `200 ether > 100 ether`. The library's own **low-s guard**
(which blocks the classic `s → N−s` value-malleability) is what makes the compact
re-encoding lossless: low-s guarantees `s`'s top bit is free to carry EIP-2098's parity
bit. Full analysis in [NOTES.md](NOTES.md).

## Project layout

- [src/Forger.sol](src/Forger.sol) — level contract (ERC20 minted via owner ECDSA signature)
- [src/ForgerFactory.sol](src/ForgerFactory.sol) — level factory (win check: `totalSupply() > 100 ether`)
- [src/base/Level.sol](src/base/Level.sol) — Ethernaut `Level` base contract
- [exploit/SignatureMalleability.sol](exploit/SignatureMalleability.sol) — library: 65-byte → 64-byte EIP-2098 re-encoding
- [test/ForgerSolverTest.t.sol](test/ForgerSolverTest.t.sol) — local proof the exploit works
- [script/ForgerSolverScript.s.sol](script/ForgerSolverScript.s.sol) — on-chain solver
- [get_instance.sh](get_instance.sh) — create a level instance and write `INSTANCE_ADDRESS` to `.env`
- [NOTES.md](NOTES.md) — recon notes, full vulnerability analysis, and lessons

## Setup

OpenZeppelin **v4.6.0** is installed (the version `Forger.sol` pins) and remapped for
both the level's imports and the base's `Ownable`:

- `openzeppelin-contracts-v4.6.0/` → `lib/openzeppelin-contracts-v4.6.0/contracts/` (ERC20, ECDSA)
- `openzeppelin-contracts-08/` → same clone (`base/Level.sol`'s `Ownable`)

Remapped in [remappings.txt](remappings.txt). `foundry.toml` sets `evm_version = "prague"`.
`forge-std` is a submodule (v1.18.0).

```shell
forge build
forge test      # test/ForgerSolverTest.t.sol — mints with both encodings, asserts totalSupply == 200 ether
```

## Reproducing the solve on-chain (Sepolia)

Signing uses a Foundry keystore account named `TestAccount` (so no private key on disk);
`.env` holds `RPC_URL` and, after step 1, `INSTANCE_ADDRESS`. The exploit mint is
permissionless, but **the account that creates the instance must also submit it** — here
`TestAccount` throughout.

```shell
# 1. create the instance (signs with TestAccount, writes INSTANCE_ADDRESS to .env)
./get_instance.sh

# 2. run the exploit: two redemptions (65-byte then 64-byte) in one broadcast.
#    --gas-estimate-multiplier 500: Foundry under-estimates vs live Sepolia (see below).
#    --start-fresh: if a prior attempt failed, don't --resume its under-gassed txs.
forge script script/ForgerSolverScript.s.sol --rpc-url $RPC_URL \
  --account TestAccount --broadcast --gas-estimate-multiplier 500 --start-fresh

# 3. verify, then submit the INSTANCE (not the level) from TestAccount
cast call $INSTANCE_ADDRESS "totalSupply()(uint256)" --rpc-url $RPC_URL   # expect 200 ether
cast send 0xa3e7317E591D5A0F1c605be1b3aC4D2ae56104d6 "submitLevelInstance(address)" \
  $INSTANCE_ADDRESS --account TestAccount --gas-limit 1000000 --rpc-url $RPC_URL
```

## Gas gotcha (carried over from the previous level)

Foundry's local EVM under-prices gas vs live Sepolia. Each mint here needed **~362k**
on-chain but was budgeted ~147k off the revm estimate, so the first attempt's txs ran
**out of gas** (`gasUsed == gasLimit`) even though simulation passed — and `cast run`
"succeeds" misleadingly because it replays in the same low-priced EVM. Trust the live
node: `cast estimate <to> <sig> --from <player>` for the real number, `cast call … --from`
for the real revert reason, and set explicit `--gas-limit` / a large
`--gas-estimate-multiplier` with margin (unused gas refunds).

## Key takeaways

- **Never key a single-use/replay guard on raw signature bytes.** Signatures are
  malleable in value (`s → N−s`) and encoding (65-byte vs 64-byte EIP-2098). Key on the
  message hash / a nonce, or the recovered signer + message — something canonical.
- **A low-s guard stops value-malleability but not encoding-malleability** — and here it
  *enables* the compact swap by guaranteeing the free top bit EIP-2098 reuses.
- **`ECDSA.recover(bytes)` (OZ v4.x) accepts both 65- and 64-byte forms** — one
  signer+message, multiple accepted encodings.
- **Canonicalization gaps are a bug class:** when two byte strings are "equal" to one
  function but "different" to another, exploit the gap.
- **Operationally:** trust the live node for gas/reverts, set explicit gas, and submit
  the instance from the account that created it.
