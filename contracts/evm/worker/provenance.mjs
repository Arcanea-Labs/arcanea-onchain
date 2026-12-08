#!/usr/bin/env node
// Provenance read/prepare worker.
//
// READ-ONLY against the chain. It never signs and never holds a key. It:
//   1. fingerprints a real file (content hash) and its metadata sidecar,
//   2. optionally checks the registry to see if the work is already registered,
//   3. prints the exact call Frank signs to register it (calldata + cast command).
//
// This keeps the money/signing boundary intact: the worker prepares, a human signs.
//
// Usage:
//   node provenance.mjs --file ./art.png --uri ipfs://.../art.png \
//     [--meta ./art.vis.provenance.json] [--json] \
//     [--registry 0xRegistryAddress] [--rpc https://sepolia.base.org] \
//     [--cast "C:\\Users\\frank\\.foundry\\bin\\cast.exe"]
//
// Env fallbacks: REGISTRY_ADDRESS, BASE_SEPOLIA_RPC_URL (or RPC_URL), CAST_BIN.

import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import { execFileSync } from "node:child_process";
import { homedir } from "node:os";
import { join } from "node:path";

function parseArgs(argv) {
  const out = {};
  for (let i = 2; i < argv.length; i += 1) {
    const a = argv[i];
    if (!a.startsWith("--")) continue;
    const key = a.slice(2);
    const val = argv[i + 1] && !argv[i + 1].startsWith("--") ? argv[++i] : "true";
    out[key] = val;
  }
  return out;
}

function sha256Hex(path) {
  const buf = readFileSync(path);
  return "0x" + createHash("sha256").update(buf).digest("hex");
}

function defaultCastBin() {
  if (process.env.CAST_BIN) return process.env.CAST_BIN;
  if (process.platform === "win32") {
    return join(homedir(), ".foundry", "bin", "cast.exe");
  }
  return "cast";
}

function cast(cmdArgs) {
  return execFileSync(defaultCastBin(), cmdArgs, { encoding: "utf8" }).trim();
}

function main() {
  const args = parseArgs(process.argv);
  const file = args.file;
  if (!file) {
    console.error("missing --file <path to the work>");
    process.exit(2);
  }

  const contentHash = sha256Hex(file);
  const metadataHash = args.meta ? sha256Hex(args.meta) : "0x" + "0".repeat(64);
  const uri = args.uri && args.uri !== "true" ? args.uri : "";
  const registry = args.registry || process.env.REGISTRY_ADDRESS || "";
  const rpc = args.rpc || process.env.BASE_SEPOLIA_RPC_URL || process.env.RPC_URL || "";
  const wantJson = args.json === "true" || args.json === true;

  const result = {
    file,
    uri,
    contentHash,
    metadataHash,
    registry: registry || null,
    rpc: rpc || null,
    registered: null,
    provenanceId: null,
    nextId: null,
  };

  if (registry && rpc) {
    result.registered = cast(["call", registry, "exists(bytes32)(bool)", contentHash, "--rpc-url", rpc]) === "true";
    result.nextId = cast(["call", registry, "nextId()(uint256)", "--rpc-url", rpc]);
    if (result.registered) {
      result.provenanceId = cast([
        "call",
        registry,
        "idByContentHash(bytes32)(uint256)",
        contentHash,
        "--rpc-url",
        rpc,
      ]);
    }
  }

  try {
    result.calldata = cast(["calldata", "register(bytes32,bytes32,string)", contentHash, metadataHash, uri]);
  } catch (e) {
    result.calldata = null;
    result.calldataError = e.message;
  }

  if (wantJson) {
    console.log(JSON.stringify(result, null, 2));
    return;
  }

  console.log("contentHash :", contentHash);
  console.log("metadataHash:", metadataHash);
  console.log("uri         :", uri || "(none provided)");
  if (registry && rpc) {
    console.log("registered  :", result.registered);
    console.log("nextId      :", result.nextId);
    if (result.registered) console.log("provenanceId:", result.provenanceId, "(already on-chain, nothing to sign)");
  } else {
    console.log("registered  : (skipped - pass --registry and --rpc to check the chain)");
  }

  console.log("\n--- PREPARED (Frank signs this; the worker does not) ---");
  console.log("calldata:", result.calldata || "(cast calldata failed)");
  console.log(
    "\ncast send <REGISTRY> \\\n  \"register(bytes32,bytes32,string)\" " +
      contentHash +
      " " +
      metadataHash +
      ' \\"' +
      uri +
      '\\" \\\n  --rpc-url ' +
      (rpc || "<RPC_URL>") +
      " --private-key <YOUR_KEY>",
  );
}

main();
