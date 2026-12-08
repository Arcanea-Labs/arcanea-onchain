# Provenance proof — the on-chain worker loop, end to end

This is the first real on-chain artifact in the estate: a dependency-free
`ProvenanceRegistry` that records an immutable fingerprint of a creative work and
its metadata sidecar, plus a read-only worker that prepares the registration.

It exists to prove the **on-chain plane** works, at zero financial risk, with the
money boundary intact: the worker reads and prepares, a human signs.

## What is proven, and where the line is

| Step | Who | Safe? |
|---|---|---|
| Compile + unit tests | agent (local) | yes, no chain |
| Full deploy -> register -> read on a local `anvil` chain | agent (local, throwaway key) | yes, no real network, no value |
| Read the registry on Base Sepolia | agent (read-only RPC) | yes, no key |
| **Deploy to Base Sepolia** | **human signs** (funded testnet key) | testnet, zero value |
| **Register a work (mint provenance)** | **human signs** (their wallet) | testnet, zero value |

## 1. Local proof (no network, no value) — the agent runs this

> anvil prints its ten funded test accounts and their keys on startup. Account 0
> (`<ANVIL_DEFAULT_KEY_0>` below) is the standard, publicly documented anvil test
> key. It holds no value and only ever talks to your local chain.

```bash
# terminal A: local chain
anvil --port 8545

# terminal B: deploy, register, read  (local only, zero value)
forge create src/ProvenanceRegistry.sol:ProvenanceRegistry \
  --rpc-url http://127.0.0.1:8545 \
  --private-key <ANVIL_DEFAULT_KEY_0> \
  --broadcast

cast send <DEPLOYED> "register(bytes32,bytes32,string)" \
  0x<contentHash> 0x<metadataHash> "ipfs://example" \
  --rpc-url http://127.0.0.1:8545 \
  --private-key <ANVIL_DEFAULT_KEY_0>

cast call <DEPLOYED> "get(uint256)((address,bytes32,bytes32,uint64,string))" 1 \
  --rpc-url http://127.0.0.1:8545
```

If `get(1)` returns the creator, hashes, timestamp and uri, the loop is real.

## 2. Deploy to Base Sepolia — the human signs this

```bash
cp .env.example .env      # fill DEPLOYER_PRIVATE_KEY (throwaway testnet key) + RPC
# fund the deployer address from https://www.alchemy.com/faucets/base-sepolia
set -a; . ./.env; set +a         # or: export the two vars
forge script script/DeployProvenance.s.sol \
  --rpc-url "$BASE_SEPOLIA_RPC_URL" --broadcast
```

Record the deployed address. That is the only irreversible step, and it spends
testnet gas the faucet gave you, not money.

## 3. Register a real work with the read-only worker

```bash
node worker/provenance.mjs \
  --file ./some-generated-art.png \
  --meta ./some-generated-art.vis.provenance.json \
  --uri ipfs://.../some-generated-art.png \
  --registry <DEPLOYED> \
  --rpc https://sepolia.base.org
```

The worker prints the content hash, the metadata hash, whether it is already
registered, and the exact `cast send` / calldata to register it. You sign that
on-chain step. Re-running the worker is idempotent: one record per content hash.

## Why this shape

- **No admin keys, no upgrade path, no funds.** Nothing to steal, nothing to pause.
- **One record per contentHash.** Duplicate registration reverts, so the worker can run forever.
- **The metadata hash links the chain to the `.vis.provenance.json` sidecar**, which is the estate's
  existing reproducibility standard (`AGENTS.md` §10). On-chain provenance of off-chain provenance.

## Next steps after this proof

1. Register an actual generated image + its sidecar, and link the tx in the image's provenance record.
2. Add a `Solana`/Metaplex equivalent under `contracts/solana` once Base Sepolia is green.
3. Bitcoin: a receive address + Lightning for payments only. Bitcoin is not a smart-contract platform.
