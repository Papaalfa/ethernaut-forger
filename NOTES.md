# Forger — Recon Notes

**Status: SOLVED ✅** — level 40 (index 39, 0-based), difficulty 5, author Draiakoo.
Vulnerability: **ECDSA signature malleability via EIP-2098 compact encoding** — the
replay guard keys on the signature *bytes*, but one owner signature has two byte
encodings that `ECDSA.recover` accepts, so it can be redeemed twice.

## 1. Win condition

> What exactly must be true when I submit the instance?

- `ForgerFactory.validateInstance` returns `instance.totalSupply() > 100 ether`.
- The ERC-20 only grows supply via `_mint`, which is reachable only through
  `createNewTokensFromOwnerSignature`. One redemption of the shipped signature mints
  exactly `100 ether` — not `> 100`. So I need **at least two** successful redemptions.
- It doesn't matter *who* holds the tokens (no per-address balance check), only total
  supply — so minting twice to the signed `receiver` (`0x1D96…`) is fine.

## 2. Authorization model

> Who can do what? For each state-changing function: who may call it, every
> gate/condition that must hold, and how each is enforced.

| Function | Who can call it | Gates / conditions that must hold | How each is enforced |
| -------- | --------------- | --------------------------------- | -------------------- |
| `createNewTokensFromOwnerSignature` | **anyone** (no `msg.sender` gate) | `block.timestamp <= deadline`; `!signatureUsed[keccak256(signature)]`; `ECDSA.recover(messageHash, signature) == owner` | `require` + `require` + `ECDSA.recover` compare |
| `invalidateSignature` | `owner` only | `msg.sender == owner` | `require(msg.sender == owner)` |

## 3. Trusted inputs / assumptions

> Every input or condition the contract relies on. For each: where does it come
> from, who controls it, can it be bypassed or faked?

| Input / assumption | Relied on by | Controlled by | Can it be bypassed / faked? |
| ------------------ | ------------ | ------------- | --------------------------- |
| `keccak256(signature)` uniquely identifies "this authorization" (the single-use key) | the replay guard | the **caller** (picks the encoding) | **Yes.** One `(r,s,v)` has ≥2 byte-encodings `recover` accepts — 65-byte `r‖s‖v` and 64-byte EIP-2098 `r‖vs` — each with a *different* `keccak256`. The guard sees them as two different signatures. |
| low-s rule makes `recover` reject the `s → N−s` malleability | `ECDSA.recover` | — | The value-malleability path **is** blocked. But low-s also guarantees `s`'s top bit is free — which is exactly the bit the compact encoding reuses, making the encoding swap lossless. The guard that closes one malleability *enables* the other. |
| `messageHash = keccak256(abi.encode(receiver, amount, salt, deadline))` | the signed message | `owner` (fixed, pre-signed) | Can't change any field — I must replay the exact signed params, so the tokens go to the signed `receiver` and amount stays `100 ether`. Fine for a supply-only win. |
| `owner` key never leaks | signature authenticity | owner | Not needed — I don't forge a *new* signature, I re-encode the *existing valid* one. |

## 4. Public information

> Everything visible on-chain or in the level setup.

- `ForgerFactory.createInstance` → `new Forger()`; no funds, no params. Fresh instance:
  `totalSupply() == 0`, `signatureUsed` empty, `owner == 0xC9CAF9e17BBb4e4D27810d97d2C2a467A701e0D5`.
- The contract **ships a valid owner signature in a comment** — good for `100 ether`:
  - `signature = f7346595…0825fb1c` (65 bytes; `v = 0x1c = 28`)
  - `receiver = 0x1D96F2f6BeF1202E4Ce1Ff6Dad0c2CB002861d3e`, `amount = 100 ether`
  - `salt = 0x044852…116d`, `deadline = type(uint256).max` (never expires)
- Win check: `validateInstance` → `totalSupply() > 100 ether`.
- Source public; OZ **v4.6.0**, Solidity `0.8.30`.

## 5. Library assumptions

> What do the OZ functions used here (ERC20, ECDSA v4.6.0) actually guarantee?

- `ECDSA.recover(bytes32 hash, bytes memory signature)` (OZ v4.6.0) **branches on
  `signature.length`**: `65` → split `r,s,v`; **`64` → EIP-2098 compact `r, vs`**
  (`s = vs & 0x7fff…ff`, `v = (vs >> 255) + 27`). Both paths feed the same
  `tryRecover(hash, v, r, s)`. → *One signature, two accepted byte layouts.*
- That inner `tryRecover` enforces **low-s** (`s ≤ N/2`, else `InvalidSignatureS`) and
  `v ∈ {27,28}`. This kills the classic `s → N−s` value-malleability.
- Low-s ⇒ `s < 2²⁵⁵` ⇒ bit 255 of `s` is 0 ⇒ it's free to carry `yParity = v−27`.
  So re-packing a low-s 65-byte sig into 64-byte compact form is **lossless**.
- `_mint` bumps `totalSupply`; only `createNewTokensFromOwnerSignature` reaches it.

## 6. Observations & oddities

- The replay guard keys on `keccak256(signature)` — the **raw bytes** — not on the
  recovered signer + message, and not on a per-message nonce. That's the whole flaw:
  "same authorization" is defined by byte identity, but signatures aren't byte-unique.
- `recover(bytes)` silently accepting both 65- and 64-byte forms is the enabling
  library behavior.
- `deadline = type(uint256).max` and a fixed `salt` don't help the defender — replaying
  the exact signed params keeps the hash valid forever.
- `invalidateSignature` is `owner`-only, so a third party can't pre-burn the signature
  to grief you — and you don't need it anyway.

## 7. Hypotheses

- **Forge a brand-new owner signature.** ❌ Needs the owner's private key.
- **`s → N−s` value malleability** to get a second valid sig. ❌ Blocked by the low-s guard.
- **Re-encode the existing sig as EIP-2098 compact (64-byte).** ✅ Same signer, same
  message, different bytes → different `keccak256` → the single-use guard treats it as
  new. Redeem the 65-byte form and the 64-byte form = two mints. Verified by the test.

## 8. Plan

> Ordered steps from the current state to the win condition. (As built.)

Starting state: fresh instance, `totalSupply == 0`, both encodings unused.

1. Redeem the shipped **65-byte** signature → mint `100 ether` (marks
   `keccak256(65-byte)` used).
2. Re-encode the same `(r, s, v)` to its **64-byte** EIP-2098 compact form:
   `vs = s | ((v − 27) << 255)`, signature = `r ‖ vs`
   (see [exploit/SignatureMalleability.sol](exploit/SignatureMalleability.sol)).
3. Redeem the 64-byte form → mint another `100 ether` (different `keccak256`, passes the
   guard, same `owner` recovered).
4. `totalSupply() == 200 ether > 100 ether`. Submit the instance.

## 9. Technical takeaways (transferable)

- **Never key a replay/single-use guard on raw signature bytes.** Signatures are
  malleable both in *value* (`s → N−s`) and in *encoding* (65-byte vs 64-byte EIP-2098).
  Key the guard on the signed **message hash / a nonce**, or on the recovered signer +
  message — something canonical that one signature maps to uniquely.
- **A low-s guard stops value-malleability but not encoding-malleability** — and it
  actively *enables* the compact-encoding swap by guaranteeing the free top bit EIP-2098
  needs. Closing one malleability opened another.
- **`ECDSA.recover(bytes)` (OZ v4.x) accepts both 65- and 64-byte signatures.** If you
  use it as an identity, remember one signer+message has multiple accepted encodings.
- **EIP-2098 compact form:** `vs = s` with `yParity = v − 27` folded into bit 255; a
  64-byte `r‖vs` instead of 65-byte `r‖s‖v`.
- **General pattern — canonicalization gaps.** When two distinct byte strings are "equal"
  to one function (`recover`) but "different" to another (`keccak256` guard), that gap is
  the bug. Hunt for places where an identity is computed over a non-canonical encoding.

## 10. Solution artifacts

- [exploit/SignatureMalleability.sol](exploit/SignatureMalleability.sol) — library: `toCompact(65-byte) → 64-byte` EIP-2098 re-encoding.
- [test/ForgerSolverTest.t.sol](test/ForgerSolverTest.t.sol) — local proof: mint with both encodings, assert `totalSupply() > 100 ether`.
- [script/ForgerSolverScript.s.sol](script/ForgerSolverScript.s.sol) — on-chain solver: both redemptions in one broadcast.
- [get_instance.sh](get_instance.sh) — create the instance, write `INSTANCE_ADDRESS` to `.env`.

## 11. On-chain execution & gas lessons (operational)

Same story as the previous level: the exploit was right the first try; the only
on-chain friction was gas.

- **Foundry's local EVM under-prices gas vs live Sepolia**, unevenly. Here each mint
  needed **~362,425** gas on-chain, but `forge script` budgeted only ~147k off its revm
  estimate → both txs ran **out of gas** (`gasUsed == gasLimit`) despite the simulation
  passing. `cast call … --from <player>` on the live node confirmed the logic was fine
  (returned `0x`) and gave the real gas number.
- **Fix:** re-run with `--gas-estimate-multiplier 500` (scales the low estimate past the
  real need; unused gas refunds, so margin is free). Add `--start-fresh` when a previous
  broadcast failed and you've changed gas/args, so forge doesn't try to `--resume` the
  old under-gassed txs.
- **Diagnosis tools:** `cast receipt <tx> status`/`gasUsed` vs `cast tx <tx> gas`
  (`gasUsed == gasLimit` ⇒ OOG); `cast estimate`/`cast call --from` for the real number
  and revert reason.
- **Submit the INSTANCE, from its creator.** `submitLevelInstance(<instance>)` must come
  from the account that created the instance (here `TestAccount`, used throughout).
