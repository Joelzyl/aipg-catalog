# aipg-catalog — signed Luau capability-script catalog; the open trust anchor for the closed-source roblox-plugin-gateway plugin

<!-- portfolio-meta: {"status":"working"} -->

## What this is
Public, auditable source-of-truth catalog of Luau scripts that the (closed-source) Roblox gateway
plugin inserts into users' place files: 22 authored capability scripts (NPC behavior runners, vehicle
chassis, capability handlers, persistence) plus JSON asset catalogs (vehicles, NPCs, hair, outfits,
emotes, etc.). Everything ships under an Ed25519-signed manifest with per-script SHA-256 so the plugin
can prove it received exactly what's in this repo. Supports `roblox-plugin-gateway`; not a standalone
product. Maturity: working.

## Stack
Luau (the authored scripts), Node.js ESM (`.mjs` build/verify tooling), TypeScript + Zod (catalog
schema), Ed25519 + SHA-256 (signing chain), GitHub Actions (CI verify + release signing).

## Key paths (read these first)
- `README.md` — the trust model (4-step plugin verification, signing chain, contributor flow).
- `scripts/build-manifest.mjs` — regenerates `capability_scripts.json` and signs the manifest; holds the canonical-bytes encoder.
- `scripts/verify-manifest.mjs` — local/CI verifier; recomputes SHAs + canonical bytes and checks the signature.
- `schemas/catalog-schema.ts` — Zod spec for the JSON catalog payloads (derived from the gateway's `packages/plugin-sdk/src/catalog-schema.ts`; the two have **drifted** — aipg adds decals + layered_clothing, the gateway adds trees).
- `capability_scripts/<category>/*.luau` — the authored sources (behavior_runners, chassis, capabilities, persistence).
- `catalogs/*.json` — curated asset catalogs the plugin inserts (vehicles, npcs, outfits, decals, ...).

## Conventions
- Scripts live under `capability_scripts/<category>/`; ids are `<dir>.<basename>` (e.g.
  `behavior_runners.patrol_v1`). Filenames carry a `_vN` version suffix.
- Adding/editing a script: edit the `.luau`, bump `capability_scripts/manifest-version.txt`
  (monotonic integer), then run `node scripts/build-manifest.mjs` to regenerate
  `capability_scripts.json` + re-sign. Never hand-edit generated artifacts.
- Signing needs `CATALOG_SIGNING_KEY_PRIVATE` (base64 raw 32-byte Ed25519 seed) in the env. The
  canonical private key is a Cloudflare Worker secret in the gateway; locally use a test seed only.
- CI (`.github/workflows/verify.yml`) runs the verifier on every PR; a tampered manifest cannot merge.

## Do not touch / gotchas
- **Canonical signing-bytes invariant.** `canonicalManifestBytes()` in `scripts/build-manifest.mjs`
  (and the matching reconstruction in `verify-manifest.mjs`) must stay BYTE-IDENTICAL to the gateway's
  `packages/plugin-sdk/src/sign-manifest.ts`. The encoding is `JSON.stringify({ version, scripts })`
  where `scripts` is `[{ id, sha }]` sorted by `id`, minimal whitespace. If this diverges, the plugin
  rejects every payload from the gateway. Changing it is a coordinated cross-repo change.
- Generated/signing artifacts — do not edit by hand: `manifest.json` (~90 KB, duplicates the `.luau`
  sources), `capability_scripts/capability_scripts.json`, `manifest.sig`, `manifest.pubkey`.
- `manifest.pubkey` is pinned inside the plugin; rotating the key requires a coordinated plugin update.
- Secrets: reading `.env` or the signing seed locally is allowed when a task needs it (Joel's own keys); never commit them or print/log/leak the values.

## Status / source of truth
`README.md` is authoritative for the trust model and contributor flow. The signing-bytes invariant is
defined jointly by `scripts/build-manifest.mjs` here and `packages/plugin-sdk/src/sign-manifest.ts` in
the `roblox-plugin-gateway` monorepo — they are the source of truth for the wire format.
