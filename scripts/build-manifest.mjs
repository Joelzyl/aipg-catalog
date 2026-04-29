#!/usr/bin/env node
/**
 * build-manifest.mjs — regenerate capability_scripts.json + sign manifest.
 *
 * Walks capability_scripts/<category>/*.luau, recomputes SHA-256 per script,
 * writes capability_scripts.json with `{ manifest_version, items }`,
 * builds canonical bytes (sorted by id, minimal-whitespace JSON), signs
 * with Ed25519 using the CATALOG_SIGNING_KEY_PRIVATE env var (base64-
 * encoded raw 32-byte seed), and writes manifest.json + manifest.sig +
 * manifest.pubkey at the repo root.
 *
 * Run after editing any capability_scripts/.luau file.
 *
 * Usage:
 *   CATALOG_SIGNING_KEY_PRIVATE=<base64 seed> node scripts/build-manifest.mjs
 *
 * The exact same canonical-bytes function lives in the AIPG monorepo
 * at packages/plugin-sdk/src/sign-manifest.ts. They MUST stay in sync —
 * if the canonical encoding diverges, the plugin will reject every
 * payload from the gateway.
 */

import { readFileSync, writeFileSync, readdirSync, statSync } from "node:fs";
import { resolve, join, dirname, basename } from "node:path";
import { fileURLToPath } from "node:url";
import { createHash, createPrivateKey, createPublicKey, sign } from "node:crypto";

const __dirname = dirname(fileURLToPath(import.meta.url));
const repoRoot = resolve(__dirname, "..");
const csRoot = resolve(repoRoot, "capability_scripts");

const CATEGORIES = [
  { dir: "behavior_runners", category: "behavior_runner" },
  { dir: "chassis", category: "chassis" },
  { dir: "capabilities", category: "capability_handler" },
  { dir: "persistence", category: "persistence" }
];

function loadCategory({ dir, category }) {
  const path = resolve(csRoot, dir);
  let files;
  try {
    files = readdirSync(path).filter((f) => f.endsWith(".luau"));
  } catch {
    return [];
  }
  return files.map((f) => {
    const fullPath = join(path, f);
    const source = readFileSync(fullPath, "utf8");
    const sha = createHash("sha256").update(source).digest("hex");
    const baseName = basename(f, ".luau");
    const m = baseName.match(/^(.+)_v(\d+)$/);
    const name = m ? m[1] : baseName;
    const version = m ? `v${m[2]}` : "v1";
    return {
      id: `${dir}.${baseName}`,
      name,
      version,
      category,
      run_context: "Server",
      requires_permission: true,
      source,
      source_sha256: sha
    };
  });
}

function readManifestVersion() {
  const versionPath = resolve(csRoot, "manifest-version.txt");
  try {
    const raw = readFileSync(versionPath, "utf8").trim();
    const n = Number.parseInt(raw, 10);
    if (Number.isFinite(n) && n > 0) return n;
  } catch {
    /* fall through */
  }
  return 1;
}

function canonicalManifestBytes(version, scripts) {
  const sorted = scripts
    .map((s) => ({ id: String(s.id), sha: String(s.source_sha256) }))
    .sort((a, b) => (a.id < b.id ? -1 : a.id > b.id ? 1 : 0));
  return Buffer.from(JSON.stringify({ version, scripts: sorted }), "utf8");
}

const items = CATEGORIES.flatMap(loadCategory);
const manifestVersion = readManifestVersion();

writeFileSync(
  resolve(csRoot, "capability_scripts.json"),
  JSON.stringify({ manifest_version: manifestVersion, items }, null, 2),
  "utf8"
);

const canonicalBuf = canonicalManifestBytes(manifestVersion, items);

const seedB64 = process.env.CATALOG_SIGNING_KEY_PRIVATE;
if (!seedB64) {
  console.error("Missing CATALOG_SIGNING_KEY_PRIVATE env var. Cannot sign.");
  console.error("Set it to the base64-encoded raw 32-byte Ed25519 seed.");
  process.exit(1);
}
const seedBuf = Buffer.from(seedB64, "base64");
if (seedBuf.length !== 32) {
  console.error(`CATALOG_SIGNING_KEY_PRIVATE must decode to 32 bytes (got ${seedBuf.length})`);
  process.exit(1);
}
const pkcs8 = Buffer.concat([
  // RFC 8410 PKCS#8 PrivateKeyInfo prefix for Ed25519.
  Buffer.from("302e020100300506032b657004220420", "hex"),
  seedBuf
]);
const privKey = createPrivateKey({ key: pkcs8, format: "der", type: "pkcs8" });
const pubKey = createPublicKey(privKey);
const spki = pubKey.export({ format: "der", type: "spki" });
const pubRaw = spki.subarray(spki.length - 32);

const sigBuf = sign(null, canonicalBuf, privKey);
const sigHex = sigBuf.toString("hex");
const pubHex = pubRaw.toString("hex");

writeFileSync(
  resolve(repoRoot, "manifest.json"),
  JSON.stringify(
    {
      manifest_version: manifestVersion,
      scripts: items,
      signed_bytes: canonicalBuf.toString("utf8")
    },
    null,
    2
  ),
  "utf8"
);
writeFileSync(resolve(repoRoot, "manifest.sig"), sigHex + "\n", "utf8");
writeFileSync(resolve(repoRoot, "manifest.pubkey"), pubHex + "\n", "utf8");

console.log(`manifest_version=${manifestVersion}`);
console.log(`item_count=${items.length}`);
console.log(`canonical_bytes=${canonicalBuf.length} bytes`);
console.log(`signature=${sigHex}`);
console.log(`public_key=${pubHex}`);
console.log("Wrote manifest.json, manifest.sig, manifest.pubkey at repo root.");
