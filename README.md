# Ethernaut — Forger

**Status: IN PROGRESS**

Level: https://ethernaut.openzeppelin.com/level/0xd3653C916C68d503d8A74E38956c8Be3252A0714

Level 40 (index 39, 0-based in Ethernaut's deploy map) · difficulty 5 · author Draiakoo

## Description

This is the Forger, the token printer your mom warned you about.

This ERC-20 hands out mint passes signed by the owner... or so they say.

One golden signature already exists, good for 100 shiny tokens.

The team insists the pass is single-use and perfectly safe.

Your goal? Making the total supply greater than 100 tokens.

Get creative, stay sharp, and may your forgeries be legendary.

## Project layout

- [src/Forger.sol](src/Forger.sol) — level contract (ERC20 minted via owner ECDSA signature)
- [src/ForgerFactory.sol](src/ForgerFactory.sol) — level factory (instance setup + win check: `totalSupply() > 100 ether`)
- [src/base/Level.sol](src/base/Level.sol) — Ethernaut `Level` base contract
- `exploit/` — reusable attack tooling (add as needed)
- `script/` — on-chain solver (add when ready)
- `test/` — local exploit proof (add when ready)
- [NOTES.md](NOTES.md) — recon notes
- [get_instance.sh](get_instance.sh) — create a level instance and write `INSTANCE_ADDRESS` to `.env`

## Setup

OpenZeppelin **v4.6.0** is installed (the version `Forger.sol` pins) and remapped for
both the level's imports and the shared `Level` base's `Ownable`:

- `openzeppelin-contracts-v4.6.0/` → `lib/openzeppelin-contracts-v4.6.0/contracts/` (ERC20, ECDSA)
- `openzeppelin-contracts-08/` → same clone (the `base/Level.sol` `Ownable` import)

Remapped in [remappings.txt](remappings.txt). `foundry.toml` sets
`evm_version = "prague"` to match live Sepolia. `forge-std` is a submodule (v1.18.0).

```shell
forge build
forge test
```

## Running on-chain (Sepolia)

Copy `.env` and fill in your own `RPC_URL`, `PRIVATE_KEY`, `PLAYER_ADDRESS`, then:

```shell
./get_instance.sh    # creates the instance, writes INSTANCE_ADDRESS to .env
```

> Gas note (carried over from the previous level): Foundry's local gas estimates
> can run well below what live Sepolia charges. If a state-changing tx fails,
> check `cast receipt <tx> status`/`gasUsed` vs `cast tx <tx> gas`, get the real
> number with `cast estimate … --from <player>`, and set an explicit `--gas-limit`
> with margin. **Submit the INSTANCE address, not the level address.**
