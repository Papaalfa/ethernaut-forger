# Forger — Recon Notes

**Status: IN PROGRESS** — level 40 (index 39, 0-based), difficulty 5, author Draiakoo.
ERC-20 that mints from an owner-signed message (ECDSA). Win: `totalSupply() > 100 ether`.

> Fill each section with your own answers as you work through recon. Keep it
> evidence-based: cite the line/function that justifies each claim.

## 1. Win condition

> What exactly must be true when I submit the instance?

-

## 2. Authorization model

> Who can do what? For each state-changing function: who may call it, every
> gate/condition that must hold, and how each is enforced.

| Function | Who can call it | Gates / conditions that must hold | How each is enforced |
| -------- | --------------- | --------------------------------- | -------------------- |
|          |                 |                                   |                      |

## 3. Trusted inputs / assumptions

> Every input or condition the contract relies on. For each: where does it come
> from, who controls it, can it be bypassed or faked?

| Input / assumption | Relied on by | Controlled by | Can it be bypassed / faked? |
| ------------------ | ------------ | ------------- | --------------------------- |
|                    |              |               |                             |

## 4. Public information

> Everything visible on-chain or in the level setup — deployment, constructor,
> factory `createInstance`, hard-coded values, and any artifacts (the comment in
> `createNewTokensFromOwnerSignature` ships a real signature/params — note them).

-

## 5. Library assumptions

> What do the OZ functions used here (ERC20, ECDSA at **v4.6.0**) actually do and
> guarantee? What are the ordering/encoding/validation details that matter?
> (e.g. how does `ECDSA.recover` parse a signature; what does `abi.encode` of the
> message commit to; what does v4.6.0's ECDSA do about malleability / the `v`/`s`
> ranges; how is the signature hashed/replayed-guard keyed.)

-

## 6. Observations & oddities

> Anything that looks unusual, redundant, or "too convenient".

-

## 7. Hypotheses

> Possible attack paths, and what I'd need to confirm or rule out each one.

-

## 8. Plan

> Ordered steps from the current state to the win condition.

-
