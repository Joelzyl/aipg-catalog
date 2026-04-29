import { z } from "zod";

/**
 * Zod schemas for curated-insertion catalogs. The catalogs themselves are JSON
 * files in `apps/gateway/src/data/catalogs/` and are validated against these
 * schemas at gateway startup. Loud-fail on schema mismatch.
 *
 * The schemas live in plugin-sdk because (a) they describe wire payload that
 * the plugin receives via session-exchange, and (b) plugin-sdk already has
 * zod as a dependency. `@gateway/shared` stays zero-deps.
 *
 * Keep this file in sync with the JSON files. When adding a new field, also
 * update the JSON entries (or mark the field optional with a default).
 */

// ---------------------------------------------------------------------------
// Shared building blocks
// ---------------------------------------------------------------------------

/** Inclusive [min, max] scale bounds for ScaleTo. */
export const scaleBoundsSchema = z
  .tuple([z.number().positive(), z.number().positive()])
  .refine(([min, max]) => min <= max, {
    message: "scale_bounds min must be <= max"
  });

/** Asset-source dispatch — picks which loader the plugin uses. */
export const assetSourceSchema = z.enum([
  "insert_service",
  "asset_service",
  "humanoid_description",
  "decal"
]);

/** Color bucket names for tagged-parts recolor. */
export const colorBucketSchema = z.enum(["primary", "secondary", "trim", "accent"]);

/** Behavior preset / vehicle-toggle names. Per-archetype/-style compatibility enforced by the catalog. */
export const behaviorPresetSchema = z.enum([
  "ambient",
  "passive",
  "wander",
  "patrol",
  "guard",
  "follow",
  "shopkeeper",
  "hostile",
  "drivable",
  "headlights_on",
  "horn_enabled",
  "max_speed_studs_per_sec"
]);

/** Equipment slots. */
export const equipmentSlotSchema = z.enum([
  "right_hand",
  "left_hand",
  "back",
  "head",
  "mouth",
  "claw"
]);

/** Stat fields. */
export const statFieldSchema = z.enum([
  "health",
  "max_health",
  "walk_speed",
  "run_speed",
  "jump_power",
  "hip_height"
]);

/** Appearance fields (humanoid-leaning). */
export const appearanceFieldSchema = z.enum(["hair", "outfit", "skin_tone", "face", "eye_color"]);

// ---------------------------------------------------------------------------
// Vehicle catalog
// ---------------------------------------------------------------------------

export const vehicleSupportedCustomizationsSchema = z.object({
  colors: z.array(colorBucketSchema).default([]),
  behaviors: z.array(behaviorPresetSchema).default([]),
  decal_anchors: z.array(z.string()).default([])
});

export const vehicleStyleSchema = z.object({
  id: z.string().min(1),
  description: z.string().optional(),
  asset_id: z.string(),
  asset_source: assetSourceSchema,
  default_sub_model: z.string(),
  variants: z.record(z.string(), z.string()),
  scale_bounds: scaleBoundsSchema,
  supported_customizations: vehicleSupportedCustomizationsSchema,
  recolor_buckets_via_tags: z.boolean().default(false),
  deprecated: z.boolean().default(false),
  license_note: z.string().optional()
});

export const vehicleCatalogSchema = z.object({
  catalog_version: z.number().int().positive(),
  kind: z.literal("vehicle"),
  styles: z.array(vehicleStyleSchema)
});

// ---------------------------------------------------------------------------
// NPC catalog (discriminated by archetype within each style entry)
// ---------------------------------------------------------------------------

export const npcSupportedCustomizationsSchema = z.object({
  colors: z.array(colorBucketSchema).default([]),
  appearance: z.array(appearanceFieldSchema).default([]),
  behaviors: z.array(behaviorPresetSchema).default([]),
  equipment_slots: z.array(equipmentSlotSchema).default([]),
  stats: z.array(statFieldSchema).default([])
});

export const npcDefaultAnimationsSchema = z
  .object({
    idle: z.string().optional(),
    walk: z.string().optional(),
    run: z.string().optional(),
    jump: z.string().optional(),
    fall: z.string().optional(),
    swim: z.string().optional(),
    climb: z.string().optional()
  })
  .partial()
  .default({});

const npcStyleBaseFields = {
  id: z.string().min(1),
  description: z.string().optional(),
  asset_id: z.string(),
  asset_source: assetSourceSchema,
  default_sub_model: z.string(),
  variants: z.record(z.string(), z.string()),
  scale_bounds: scaleBoundsSchema,
  supported_customizations: npcSupportedCustomizationsSchema,
  default_animations: npcDefaultAnimationsSchema,
  recolor_buckets_via_tags: z.boolean().default(false),
  deprecated: z.boolean().default(false),
  license_note: z.string().optional()
};

export const npcStyleHumanoidSchema = z.object({
  ...npcStyleBaseFields,
  archetype: z.literal("humanoid")
});

export const npcStyleAnimalSchema = z.object({
  ...npcStyleBaseFields,
  archetype: z.literal("animal")
});

export const npcStyleRobotSchema = z.object({
  ...npcStyleBaseFields,
  archetype: z.literal("robot"),
  /** Optional Material override applied when recoloring the accent bucket (e.g. "Neon" for emissive robots). */
  accent_material: z.string().optional()
});

export const npcStyleMonsterSchema = z.object({
  ...npcStyleBaseFields,
  archetype: z.literal("monster")
});

export const npcStyleCreatureSchema = z.object({
  ...npcStyleBaseFields,
  archetype: z.literal("creature")
});

export const npcStyleSchema = z.discriminatedUnion("archetype", [
  npcStyleHumanoidSchema,
  npcStyleAnimalSchema,
  npcStyleRobotSchema,
  npcStyleMonsterSchema,
  npcStyleCreatureSchema
]);

export const npcCatalogSchema = z.object({
  catalog_version: z.number().int().positive(),
  kind: z.literal("npc"),
  styles: z.array(npcStyleSchema)
});

// ---------------------------------------------------------------------------
// NPC equipment catalog
// ---------------------------------------------------------------------------

export const npcArchetypeSchema = z.enum(["humanoid", "animal", "robot", "monster", "creature"]);

export const equipmentItemSchema = z.object({
  id: z.string().min(1),
  description: z.string().optional(),
  type: z.enum(["tool", "accessory"]),
  asset_id: z.string(),
  asset_source: assetSourceSchema,
  attachment_point: equipmentSlotSchema,
  scale_offset: z.number().positive().default(1.0),
  weight_class: z.enum(["light", "medium", "heavy"]).default("medium"),
  archetype_compat: z.array(npcArchetypeSchema).default([]),
  deprecated: z.boolean().default(false),
  license_note: z.string().optional()
});

export const npcEquipmentCatalogSchema = z.object({
  catalog_version: z.number().int().positive(),
  items: z.array(equipmentItemSchema)
});

// ---------------------------------------------------------------------------
// Decal catalog
// ---------------------------------------------------------------------------

export const decalCategorySchema = z.enum([
  "racing_stripe",
  "logo",
  "license_plate",
  "race_number",
  "pattern",
  "warning"
]);

export const decalItemSchema = z.object({
  id: z.string().min(1),
  description: z.string().optional(),
  category: decalCategorySchema,
  asset_id: z.string(),
  asset_source: z.literal("decal"),
  recommended_anchors: z.array(z.string()).default([]),
  deprecated: z.boolean().default(false),
  license_note: z.string().optional()
});

export const decalCatalogSchema = z.object({
  catalog_version: z.number().int().positive(),
  items: z.array(decalItemSchema)
});

// ---------------------------------------------------------------------------
// Hair catalog (NPC appearance — `appearance.hair`)
// ---------------------------------------------------------------------------

export const hairItemSchema = z.object({
  id: z.string().min(1),
  description: z.string().optional(),
  color_family: z
    .enum([
      "black",
      "brown",
      "blonde",
      "red",
      "gray",
      "white",
      "blue",
      "green",
      "purple",
      "pink",
      "other"
    ])
    .optional(),
  length: z.enum(["short", "medium", "long"]).optional(),
  asset_id: z.string(),
  asset_source: assetSourceSchema,
  deprecated: z.boolean().default(false),
  license_note: z.string().optional()
});

export const hairCatalogSchema = z.object({
  catalog_version: z.number().int().positive(),
  items: z.array(hairItemSchema)
});

// ---------------------------------------------------------------------------
// Face catalog (NPC appearance — `appearance.face`)
// ---------------------------------------------------------------------------

export const faceItemSchema = z.object({
  id: z.string().min(1),
  description: z.string().optional(),
  mood: z.enum(["happy", "sad", "angry", "surprised", "tired", "cool", "neutral"]).optional(),
  asset_id: z.string(),
  /**
   * Source dispatch:
   *   • "dynamic_head" — `asset_id` is a Dynamic Head asset (AssetTypeId 79).
   *     Plugin sets HumanoidDescription.Head with the asset_id at rig build.
   *     This is the post-March-2026 standard (Roblox archived classic faces).
   *   • "decal" — legacy asset_id is a classic Face decal (AssetTypeId 18).
   *     Plugin sets HumanoidDescription.Face. Most classic decals are now
   *     off-sale post-archive but may still load.
   */
  asset_source: z.enum(["dynamic_head", "decal"]),
  deprecated: z.boolean().default(false),
  license_note: z.string().optional()
});

export const faceCatalogSchema = z.object({
  catalog_version: z.number().int().positive(),
  items: z.array(faceItemSchema)
});

// ---------------------------------------------------------------------------
// Hat catalog (NPC appearance — `appearance.hat`)
// ---------------------------------------------------------------------------

export const hatItemSchema = z.object({
  id: z.string().min(1),
  description: z.string().optional(),
  category: z.enum(["casual", "formal", "fantasy", "scifi", "military", "novelty"]).optional(),
  asset_id: z.string(),
  asset_source: assetSourceSchema,
  deprecated: z.boolean().default(false),
  license_note: z.string().optional()
});

export const hatCatalogSchema = z.object({
  catalog_version: z.number().int().positive(),
  items: z.array(hatItemSchema)
});

// ---------------------------------------------------------------------------
// Outfit catalog (NPC appearance — `appearance.outfit`)
//
// Roblox shirts and pants are SEPARATE assets — most outfits ship as a pair.
// Schema also accepts an optional bundle_asset_id for HumanoidDescription
// bundle ids that bring shirt + pants + body together.
// ---------------------------------------------------------------------------

export const outfitItemSchema = z
  .object({
    id: z.string().min(1),
    description: z.string().optional(),
    category: z.enum(["casual", "formal", "fantasy", "scifi", "military", "sportswear"]).optional(),
    shirt_asset_id: z.string().optional(),
    pants_asset_id: z.string().optional(),
    bundle_asset_id: z.string().optional(),
    asset_source: assetSourceSchema,
    deprecated: z.boolean().default(false),
    license_note: z.string().optional()
  })
  .refine(
    (v) => Boolean(v.bundle_asset_id) || Boolean(v.shirt_asset_id) || Boolean(v.pants_asset_id),
    {
      message:
        "outfit must specify either bundle_asset_id or at least one of shirt_asset_id / pants_asset_id"
    }
  );

export const outfitCatalogSchema = z.object({
  catalog_version: z.number().int().positive(),
  items: z.array(outfitItemSchema)
});

// ---------------------------------------------------------------------------
// Mood catalog (NPC appearance — `appearance.mood`)
//
// Drives `HumanoidDescription.MoodAnimation` (AssetTypeId 78) for Dynamic Heads.
// `static = true` pins the face to a single frame (StaticFacialAnimation = true).
// `compatible_heads` lists Dynamic Head bundle ids known to support this mood;
// wildcard `["*"]` means "compatible with all". Apply.face uses this to detect
// face-vs-mood incompatibility and emit `mood_invalidated_by_head_change`.
// ---------------------------------------------------------------------------

export const moodItemSchema = z.object({
  id: z.string().min(1),
  description: z.string().optional(),
  /** AssetTypeId 78 mood-animation asset id ("rbxassetid://N"). */
  mood_animation_asset_id: z.string(),
  /** When true, mood pins to a single frame (StaticFacialAnimation = true). */
  static: z.boolean().default(false),
  /**
   * Optional whitelist of Dynamic Head ids known to support this mood. Use
   * `["*"]` for "compatible with all". When omitted, Apply.* treats as wildcard.
   */
  compatible_heads: z.array(z.string()).default(["*"]),
  deprecated: z.boolean().default(false),
  license_note: z.string().optional()
});

export const moodCatalogSchema = z.object({
  catalog_version: z.number().int().positive(),
  items: z.array(moodItemSchema)
});

// ---------------------------------------------------------------------------
// Layered clothing catalog (NPC appearance — `appearance.layered_clothing`)
//
// Layered clothing items render as `Accessory` instances with `IsLayered = true`.
// The plugin's Apply.layeredClothing builds a `desc:SetAccessories(array, false)`
// payload. `false` keeps existing rigid `*Accessory` strings so engine-added
// Eyebrow/Eyelash from Dynamic Head face changes are preserved.
//
// `accessory_type` MUST match a `Enum.AccessoryType` member (Roblox-side).
// `default_order` is the layering z-index — items at the same `Order` overlap
// arbitrarily; conventional layering: TShirt(1) < Shirt(2) < Sweater(3) < Jacket(4).
// `default_puffiness` is 0..1 (passed verbatim to the AccessoryDescription).
// ---------------------------------------------------------------------------

export const layeredClothingAccessoryTypeSchema = z.enum([
  "Jacket",
  "Sweater",
  "TShirt",
  "Shirt",
  "Pants",
  "Shorts",
  "LeftShoe",
  "RightShoe",
  "DressSkirt"
]);

export const layeredClothingItemSchema = z.object({
  id: z.string().min(1),
  description: z.string().optional(),
  category: z
    .enum([
      "jacket",
      "sweater",
      "tshirt",
      "shirt",
      "pants",
      "shorts",
      "shoes",
      "dress_skirt",
      "other"
    ])
    .optional(),
  /** Roblox `Enum.AccessoryType` member name. Plugin maps via `Enum.AccessoryType[name]`. */
  accessory_type: layeredClothingAccessoryTypeSchema,
  asset_id: z.string(),
  asset_source: assetSourceSchema,
  /** Layering z-index. Higher = on top. Conventional: TShirt 1, Shirt 2, Sweater 3, Jacket 4. */
  default_order: z.number().int().min(0).max(20).default(1),
  /** 0..1 rendering puffiness (Roblox passes verbatim to AccessoryDescription). */
  default_puffiness: z.number().min(0).max(1).default(0),
  deprecated: z.boolean().default(false),
  license_note: z.string().optional()
});

export const layeredClothingCatalogSchema = z.object({
  catalog_version: z.number().int().positive(),
  items: z.array(layeredClothingItemSchema)
});

// ---------------------------------------------------------------------------
// Emote catalog (NPC appearance — `appearance.emotes`)
//
// Emote items pair a user-facing `name` ("Wave", "Salute") with a numeric
// emote-animation asset id. Plugin Apply.emotes invokes `desc:AddEmote(name, id)`
// for each entry, then `desc:SetEquippedEmotes({names...})` for entries with
// `equipped: true`. Roblox caps equipped emotes at 8 — plugin clamps + warns.
// ---------------------------------------------------------------------------

export const emoteItemSchema = z.object({
  id: z.string().min(1),
  description: z.string().optional(),
  /** User-facing emote name (passed verbatim to `desc:AddEmote(name, ...)`). */
  name: z.string().min(1),
  asset_id: z.string(),
  asset_source: assetSourceSchema,
  deprecated: z.boolean().default(false),
  license_note: z.string().optional()
});

export const emoteCatalogSchema = z.object({
  catalog_version: z.number().int().positive(),
  items: z.array(emoteItemSchema)
});

// ---------------------------------------------------------------------------
// V6 Phase 4 — capability scripts (authored Luau installed by capabilities)
// ---------------------------------------------------------------------------

/** RunContext for installed scripts. */
export const capabilityScriptRunContextSchema = z.enum(["Server", "Client", "Plugin"]);

/** Capability-script category — keep flat list for fast routing. */
export const capabilityScriptCategorySchema = z.enum([
  "behavior_runner", // NPC behavior presets (passive/wander/patrol/etc.)
  "chassis", // Vehicle chassis variants (Phase 5)
  "capability_handler", // Generic capability runtime (openable/container/etc.)
  "persistence" // PersistenceHelper ModuleScript (Phase 8)
]);

export const capabilityScriptItemSchema = z.object({
  /** Stable script identifier (e.g. `"behavior_runners.hostile_v1"`). Catalog signing locks this. */
  id: z.string().min(1),
  /** Short human-readable name (e.g. `"hostile"`). */
  name: z.string().min(1),
  /** Version string (e.g. `"v1"`, `"v2"`). Drift detection compares against installed version. */
  version: z.string().min(1),
  /** Routing category — used by the plugin to pick the right install path. */
  category: capabilityScriptCategorySchema,
  /** Roblox RunContext the installed Script should be set to. */
  run_context: capabilityScriptRunContextSchema,
  /**
   * Whether installation requires Plugin Script Modification permission.
   * Authored scripts always do; the prompt UX gates on this flag.
   */
  requires_permission: z.boolean(),
  /** Authored Luau source. Multi-line string. */
  source: z.string().min(1),
  /** SHA-256 of `source`. Drift detection compares this against the installed Script.Source SHA. */
  source_sha256: z.string().regex(/^[0-9a-f]{64}$/)
});

export const capabilityScriptCatalogSchema = z.object({
  items: z.array(capabilityScriptItemSchema),
  /**
   * V6 §12 / Sprint F: monotonic catalog manifest version. Bumped each
   * time a signature-affecting change ships (new script id, new SHA on an
   * existing id, or a new authored version). The plugin's AntiRollback
   * keeps a high-water mark and refuses anything older.
   *
   * Optional during the rollout window — older gateway builds emit just
   * `{ items }`. The plugin reads `payload.manifest_version` first, then
   * `capability_scripts.manifest_version`, then defaults to 1.
   */
  manifest_version: z.number().int().positive().optional()
});

export type CapabilityScriptItem = z.infer<typeof capabilityScriptItemSchema>;
export type CapabilityScriptCatalog = z.infer<typeof capabilityScriptCatalogSchema>;

// ---------------------------------------------------------------------------
// Top-level payload (what gets shipped to the plugin via session-exchange)
// ---------------------------------------------------------------------------

export const catalogPayloadSchema = z.object({
  vehicles: vehicleCatalogSchema,
  npcs: npcCatalogSchema,
  npc_equipment: npcEquipmentCatalogSchema,
  decals: decalCatalogSchema,
  hair: hairCatalogSchema,
  faces: faceCatalogSchema,
  hats: hatCatalogSchema,
  outfits: outfitCatalogSchema,
  moods: moodCatalogSchema,
  layered_clothing: layeredClothingCatalogSchema,
  emotes: emoteCatalogSchema,
  /** V6 Phase 4: authored Luau scripts installed by capabilities. */
  capability_scripts: capabilityScriptCatalogSchema.optional(),
  /**
   * V6 §12 / Sprint F: top-level manifest version. Mirrors
   * `capability_scripts.manifest_version` for plugins that read from the
   * top-level path. Optional during rollout — defaults to 1 plugin-side.
   */
  manifest_version: z.number().int().positive().optional(),
  /**
   * Hex-encoded Ed25519 signature over `signed_bytes` (64-byte signature ⇒
   * 128 hex chars). Gateway-side signer in `sign-manifest.ts` produces this
   * via Web Crypto + the CATALOG_SIGNING_KEY_PRIVATE worker secret. Plugin
   * verifies via `Internal/CatalogVerification/Verifier.lua`. Optional —
   * absent when the signing key isn't provisioned (local dev / pre-GA).
   */
  signature: z
    .string()
    .regex(/^[0-9a-f]{128}$/)
    .optional(),
  /**
   * Canonical bytes the gateway signed. Plugin re-derives the same canonical
   * form from `manifest_version` + `capability_scripts.items[].id` + per-item
   * SHA, and verifies the signature against these bytes. Sent over the wire
   * as a UTF-8 JSON string so the plugin's pure-Lua Verifier can hash it
   * directly.
   */
  signed_bytes: z.string().optional(),
  /**
   * Catalog-level kill switch. When `active` is true the plugin's
   * `Catalog.setPayload` short-circuits to KillSwitch.handle (uninstall
   * everything previously installed from this catalog version) before any
   * other check. `reason` surfaces in the user-facing dialog.
   */
  kill_switch: z
    .object({
      active: z.boolean(),
      reason: z.string().optional()
    })
    .optional()
});

// ---------------------------------------------------------------------------
// Inferred types
// ---------------------------------------------------------------------------

export type ScaleBounds = z.infer<typeof scaleBoundsSchema>;
export type AssetSource = z.infer<typeof assetSourceSchema>;
export type ColorBucket = z.infer<typeof colorBucketSchema>;
export type BehaviorPreset = z.infer<typeof behaviorPresetSchema>;
export type EquipmentSlot = z.infer<typeof equipmentSlotSchema>;
export type StatField = z.infer<typeof statFieldSchema>;
export type AppearanceField = z.infer<typeof appearanceFieldSchema>;
export type NpcArchetype = z.infer<typeof npcArchetypeSchema>;
export type DecalCategory = z.infer<typeof decalCategorySchema>;

export type VehicleStyle = z.infer<typeof vehicleStyleSchema>;
export type VehicleCatalog = z.infer<typeof vehicleCatalogSchema>;
export type NpcStyle = z.infer<typeof npcStyleSchema>;
export type NpcStyleHumanoid = z.infer<typeof npcStyleHumanoidSchema>;
export type NpcStyleAnimal = z.infer<typeof npcStyleAnimalSchema>;
export type NpcStyleRobot = z.infer<typeof npcStyleRobotSchema>;
export type NpcStyleMonster = z.infer<typeof npcStyleMonsterSchema>;
export type NpcStyleCreature = z.infer<typeof npcStyleCreatureSchema>;
export type NpcCatalog = z.infer<typeof npcCatalogSchema>;
export type EquipmentItem = z.infer<typeof equipmentItemSchema>;
export type NpcEquipmentCatalog = z.infer<typeof npcEquipmentCatalogSchema>;
export type DecalItem = z.infer<typeof decalItemSchema>;
export type DecalCatalog = z.infer<typeof decalCatalogSchema>;
export type HairItem = z.infer<typeof hairItemSchema>;
export type HairCatalog = z.infer<typeof hairCatalogSchema>;
export type FaceItem = z.infer<typeof faceItemSchema>;
export type FaceCatalog = z.infer<typeof faceCatalogSchema>;
export type HatItem = z.infer<typeof hatItemSchema>;
export type HatCatalog = z.infer<typeof hatCatalogSchema>;
export type OutfitItem = z.infer<typeof outfitItemSchema>;
export type OutfitCatalog = z.infer<typeof outfitCatalogSchema>;
export type MoodItem = z.infer<typeof moodItemSchema>;
export type MoodCatalog = z.infer<typeof moodCatalogSchema>;
export type LayeredClothingAccessoryType = z.infer<typeof layeredClothingAccessoryTypeSchema>;
export type LayeredClothingItem = z.infer<typeof layeredClothingItemSchema>;
export type LayeredClothingCatalog = z.infer<typeof layeredClothingCatalogSchema>;
export type EmoteItem = z.infer<typeof emoteItemSchema>;
export type EmoteCatalog = z.infer<typeof emoteCatalogSchema>;
export type CatalogPayload = z.infer<typeof catalogPayloadSchema>;
