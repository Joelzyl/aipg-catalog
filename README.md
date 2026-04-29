# aipg-catalog

Public source-of-truth for the AI Plugin Gateway's curated-insertion catalog.
Every Roblox Studio script the [AI Coding Assistant plugin](https://github.com/Joelzyl/roblox-plugin-gateway)
installs into a user's place file — vehicle chassis, NPC behavior runners,
openable controllers, etc. — is authored here, hashed, and shipped to the
plugin via the gateway's `/api/plugin-sessions` endpoint with a signed
manifest the plugin verifies before accepting.

## Trust model

The plugin embeds a 32-byte Ed25519 public key (`manifest.pubkey`). On every
session exchange, the gateway returns:

- `manifest_version` — monotonically increasing version integer.
- `signed_bytes` — canonical JSON of `{ version, scripts: [{id, sha}, …] }`
  sorted by id with minimal whitespace.
- `signature` — 64-byte Ed25519 signature over `signed_bytes` using the
  matching private key (held only as a Cloudflare Worker secret).
- The catalog body itself.

The plugin verifies in this order, refusing the catalog loudly on any
failure:

1. **AntiRollback** — `manifest_version >= floor` (per-plugin high-water mark).
2. **Per-script SHA-256** — every script's `source_sha256` recomputed +
   compared against the source body.
3. **Ed25519 signature** — `signed_bytes` verified against `signature` using
   the pinned public key.
4. **Denylist** — every script body scanned against a regex policy
   (no HttpService, loadstring, _G, raw asset id requires, bytecode
   markers, etc.).

Only after all four pass does the catalog become live in the plugin.

## Layout

```
aipg-catalog/
├── manifest.json          # canonical manifest (version + per-script SHA list + signed_bytes)
├── manifest.sig           # detached Ed25519 signature (hex, 128 chars)
├── manifest.pubkey        # 32-byte public key (hex, 64 chars) — pinned in the plugin
├── catalogs/              # JSON catalogs (vehicles / npcs / equipment / decals / ...)
├── capability_scripts/    # authored Luau sources
│   ├── behavior_runners/  # NPC behavior trees (ambient / patrol / hostile / ...)
│   ├── chassis/           # drivable vehicle chassis variants
│   ├── capabilities/      # openable / container / dialogue / health bar / ... runners
│   ├── persistence/       # PersistenceHelper module (DataStore guard for one-shot loots)
│   └── capability_scripts.json   # generated manifest (run scripts/build-manifest.mjs)
├── schemas/               # Zod definitions (TypeScript) describing the catalog shapes
├── scripts/
│   ├── build-manifest.mjs   # rebuilds capability_scripts.json + signs the manifest
│   └── verify-manifest.mjs  # local verifier; fails on signature mismatch
├── .github/workflows/
│   ├── verify.yml         # CI: runs verify-manifest.mjs on every PR
│   └── release.yml        # signs new versions on release tag (uses repo secret)
├── LICENSE                # MIT
└── README.md
```

## Verifying locally

```bash
node scripts/verify-manifest.mjs
# → "Manifest signature verifies. ✓"
```

This recomputes the canonical bytes from `manifest.json`, reads the
detached signature from `manifest.sig`, reads the pinned public key
from `manifest.pubkey`, and runs Node's built-in Ed25519 verifier.
A successful run means: every script in this repo matches the SHA the
manifest declares, the manifest version is at least 1, and the
signature was produced by the holder of the private key matching
`manifest.pubkey`. A failed run means tampering happened somewhere.

## Adding or modifying a script

1. Edit / add the `.luau` file under `capability_scripts/<category>/`.
2. Bump `capability_scripts/manifest-version.txt` (monotonic integer).
3. Run `node scripts/build-manifest.mjs` — recomputes per-script SHAs,
   regenerates `capability_scripts/capability_scripts.json`, rebuilds
   canonical bytes + signature.
4. Commit + open PR. CI's `verify.yml` runs `verify-manifest.mjs`
   against your branch.

The build step requires `CATALOG_SIGNING_KEY_PRIVATE` in the environment
(base64-encoded raw 32-byte Ed25519 seed). For the canonical signing
flow this lives only as a Cloudflare Worker secret on the production
control-plane worker; locally, you can paste the test seed into
`.env` for development. CI's `release.yml` uses the repo secret of the
same name.

## Why open-source

So every line of capability-script source the plugin runs in your place
file is auditable. The gateway is closed source — but what it ships to
your plugin's DataModel is publicly inspectable here, and the signing
chain proves you're getting exactly what's in this repo.

## License

MIT — see [LICENSE](LICENSE).
