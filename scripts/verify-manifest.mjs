#!/usr/bin/env node
/**
 * verify-manifest.mjs — local sanity check.
 *
 * Reads manifest.json + manifest.sig + manifest.pubkey at repo root.
 * Recomputes per-script SHA-256 from capability_scripts/<...>/*.luau
 * and compares to the manifest. Recomputes canonical bytes and
 * verifies the Ed25519 signature against the pinned public key.
 *
 * Exits 0 on full pass; non-zero with a diagnostic on any mismatch.
 *
 * Usage:
 *   node scripts/verify-manifest.mjs
 *
 * CI runs this on every PR (.github/workflows/verify.yml) so a
 * tampered manifest can never merge.
 */

import { readFileSync, readdirSync } from "node:fs";
import { resolve, join, dirname, basename } from "node:path";
import { fileURLToPath } from "node:url";
import { createHash, createPublicKey, verify } from "node:crypto";

const __dirname = dirname(fileURLToPath(import.meta.url));
const repoRoot = resolve(__dirname, "..");
const csRoot = resolve(repoRoot, "capability_scripts");

const CATEGORIES = [
  { dir: "behavior_runners", category: "behavior_runner" },
  { dir: "chassis", category: "chassis" },
  { dir: "capabilities", category: "capability_handler" },
  { dir: "persistence", category: "persistence" }
];

function loadCategoryItems({ dir, category }) {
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
    return {
      id: `${dir}.${baseName}`,
      category,
      sha
    };
  });
}

function fail(msg) {
  console.error("✗ " + msg);
  process.exit(1);
}

const manifestPath = resolve(repoRoot, "manifest.json");
const sigPath = resolve(repoRoot, "manifest.sig");
const pubkeyPath = resolve(repoRoot, "manifest.pubkey");

let manifest;
try {
  manifest = JSON.parse(readFileSync(manifestPath, "utf8"));
} catch (err) {
  fail(`Could not read/parse manifest.json: ${err.message}`);
}

const sigHex = readFileSync(sigPath, "utf8").trim();
const pubHex = readFileSync(pubkeyPath, "utf8").trim();

if (!/^[0-9a-f]{128}$/.test(sigHex)) {
  fail(`manifest.sig must be 128 hex chars, got ${sigHex.length}`);
}
if (!/^[0-9a-f]{64}$/.test(pubHex)) {
  fail(`manifest.pubkey must be 64 hex chars, got ${pubHex.length}`);
}

// 1. Re-derive per-script SHA-256 from disk and compare to the
//    declarations in manifest.scripts.
const onDisk = CATEGORIES.flatMap(loadCategoryItems);
const onDiskById = new Map(onDisk.map((i) => [i.id, i.sha]));
const declaredById = new Map(
  (manifest.scripts || []).map((s) => [s.id, s.source_sha256])
);
for (const [id, sha] of onDiskById) {
  const declared = declaredById.get(id);
  if (!declared) fail(`script ${id} present on disk but missing from manifest`);
  if (declared !== sha) {
    fail(`script ${id} sha mismatch: disk=${sha}, manifest=${declared}`);
  }
}
for (const id of declaredById.keys()) {
  if (!onDiskById.has(id)) {
    fail(`script ${id} declared in manifest but missing from disk`);
  }
}

// 2. Reconstruct canonical bytes and compare to manifest.signed_bytes.
const sortedScripts = [...declaredById.entries()]
  .sort((a, b) => (a[0] < b[0] ? -1 : a[0] > b[0] ? 1 : 0))
  .map(([id, sha]) => ({ id, sha }));
const canonical = JSON.stringify({
  version: manifest.manifest_version || 1,
  scripts: sortedScripts
});
if (canonical !== manifest.signed_bytes) {
  fail(
    "canonical bytes mismatch — rebuilt from disk doesn't match manifest.signed_bytes. " +
      "Did capability_scripts.json drift from the source files?"
  );
}

// 3. Verify the Ed25519 signature.
//    Wrap the raw 32-byte public key in SPKI for createPublicKey.
const pubRaw = Buffer.from(pubHex, "hex");
const spki = Buffer.concat([
  Buffer.from("302a300506032b6570032100", "hex"),
  pubRaw
]);
const publicKey = createPublicKey({ key: spki, format: "der", type: "spki" });
const sigBuf = Buffer.from(sigHex, "hex");
const canonicalBuf = Buffer.from(canonical, "utf8");
const ok = verify(null, canonicalBuf, publicKey, sigBuf);
if (!ok) fail("Ed25519 signature does NOT verify against manifest.pubkey");

console.log("✓ Per-script SHA-256 matches every file on disk.");
console.log("✓ Canonical bytes round-trip cleanly.");
console.log("✓ Ed25519 signature verifies.");
console.log(`Manifest version: ${manifest.manifest_version}, ${manifest.scripts.length} scripts.`);
console.log("Manifest signature verifies. ✓");
