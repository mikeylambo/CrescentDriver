# Meshy Image-to-3D T-Pose Prompts (Crescent + 4 Siblings)

Upload each character's locked sheet from `docs/refs/art-pack/` alongside its prompt below in GPT Plus (or any image model). Every prompt produces a **single orthographic front-facing symmetrical T-pose on a flat `#E8ECF2` studio background** with zero text, zero shadows, and zero bloom haze — the ideal input for Meshy Image-to-3D + Mixamo auto-rigging.

Drop the exported hero `.glb` at `assets/models/crescent_hero.glb` for instant hot-swap in Godot 4.7.

---

## 1. Crescent (Hero)
**Attach:** `docs/refs/art-pack/01-crescent-v1.1-turnaround.png`

> Using the attached Crescent turnaround sheet as strict visual reference, generate a single full-body orthographic front view of Crescent standing in a strict symmetrical T-POSE for 3D modeling (Meshy Image-to-3D). Keep every detail faithful: ~5-head heroic anime sci-fi proportions, spiky dark-brown hair with bold red-and-white crescent ear-crest, deep charcoal-navy bodysuit, pearl-white chest/shoulder armor with ice-cyan chest core, red/white wrist emitters, and pearl-white/cyan hollow-ring propulsion boots. Both arms extended straight out horizontally to the sides, palms facing down, fingers straight; legs straight and shoulder-width apart, feet flat pointing straight forward. Clean smooth cel-shaded 3D-render-ready lighting, even neutral studio light, crisp silhouette, no glow bloom haze. Solid flat light-gray `#E8ECF2` background, NO floor shadow, NO text, NO logos, NO extra panels.

---

## 2. Kanon (Electric Blue · Sunline Skyway)
**Attach:** `docs/refs/art-pack/07-kanon-v1.0-locked.jpg`

> Using the attached Kanon [B] production sheet as strict visual reference, generate a single full-body orthographic front view of Kanon standing in a strict symmetrical T-POSE for 3D modeling (Meshy Image-to-3D). Keep every detail faithful: ~5-head athletic sturdier eldest-sibling build, warm brown skin, short tight coiled dark hair, raised slim mirrored visor with Electric Blue (`#0077FF`) crescent crest and circular ice-cyan ear module, deep cobalt bodysuit under a structured pearl-white & Electric Blue asymmetrical track coat with diagonal straps, compact ice-cyan bank-shot rail on the anatomical right forearm only, and pearl-white/Electric Blue hollow-ring propulsion boots. Both arms extended straight out horizontally, palms down, fingers straight; legs straight and slightly apart, feet flat pointing forward. Even neutral studio lighting, crisp silhouette, no bloom haze. Solid flat light-gray `#E8ECF2` background, NO floor shadow, NO text, NO logos, NO extra panels.

---

## 3. Zippora (Amber Gold · Pendulum Works)
**Attach:** `docs/refs/art-pack/08-zippora-sheet.png`

> Using the attached Zippora character sheet as strict visual reference, generate a single full-body orthographic front view of Zippora standing in a strict symmetrical T-POSE for 3D modeling (Meshy Image-to-3D). Keep every detail faithful: ~5-head agile runner proportions, warm brown skin, her exact hairstyle and amber-gold headset/visor, pearl-white & amber-gold cropped speedster track jacket over deep slate bodysuit, sleek wrist cuffs, and amber-gold/pearl-white propulsion boots. Both arms extended straight out horizontally, palms down, fingers straight; legs straight and slightly apart, feet flat pointing forward. Even neutral studio lighting, crisp silhouette, no motion blur or afterimages. Solid flat light-gray `#E8ECF2` background, NO floor shadow, NO text, NO logos, NO extra panels.

---

## 4. Hector (Vivid Emerald · Canopy Terraces)
**Attach:** `docs/refs/art-pack/09-hector-sheet.png`

> Using the attached Hector character sheet as strict visual reference, generate a single full-body orthographic front view of Hector standing in a strict symmetrical T-POSE for 3D modeling (Meshy Image-to-3D). Keep every detail faithful: ~5-head broad-shouldered sturdy build, warm brown skin, his exact hairstyle and visor/headset, pearl-white & vivid emerald (`#00C775`) armored vest/jacket over deep navy bodysuit, sturdy emerald-trimmed gauntlets, and emerald/pearl-white propulsion boots. Both arms extended straight out horizontally, palms down, fingers straight; legs straight and slightly apart, feet flat pointing forward. Even neutral studio lighting, crisp silhouette. Solid flat light-gray `#E8ECF2` background, NO floor shadow, NO text, NO logos, NO extra panels.

---

## 5. Tyra (Royal Violet · Keystone Heights)
**Attach:** `docs/refs/art-pack/10a-tyra-sheet.png`

> Using the attached Tyra character sheet as strict visual reference, generate a single full-body orthographic front view of Tyra standing in a strict symmetrical T-POSE for 3D modeling (Meshy Image-to-3D). Keep every detail faithful: ~5-head poised athletic build, warm brown skin, her exact hairstyle and royal-violet crescent headset, pearl-white & royal-violet (`#7A3BFF`) structured architect coat/armor over deep indigo bodysuit, forearm hardlight projector cuffs, and her pearl-white/royal-violet propulsion boots. Both arms extended straight out horizontally, palms down, fingers straight; legs straight and slightly apart, feet flat pointing forward. Even neutral studio lighting, crisp silhouette. Solid flat light-gray `#E8ECF2` background, NO floor shadow, NO text, NO logos, NO extra panels.

---

# 4-View Orthographic T-Pose Turnaround Prompts (16:9 · Front · Right Side · Back · Left Side)

Attach BOTH the locked sheet from `docs/refs/art-pack/` AND the generated front T-pose from `docs/refs/meshy-tpose/` for 100% consistency across all 4 views.

## Turnaround Template (Swap Character Details Below)
> Using the attached character sheet and front T-pose as strict visual reference, generate a clean 16:9 full-body **4-view orthographic T-pose turnaround** arranged evenly in a single horizontal row: **Front · Right Side · Back · Left Side**. Identical character height and horizontal alignment across all 4 views (head, shoulders, waist, knees, and soles aligned). Strict symmetrical T-pose on Front & Back (arms extended straight out horizontally, palms down, legs straight shoulder-width apart); matching neutral upright profile on Right Side & Left Side. Clean cel-shaded 3D-modeling style, even neutral studio lighting, crisp silhouette, no glow bloom haze. Solid flat light-gray `#E8ECF2` background, NO floor shadows, NO text labels, NO logos, NO borders, NO inset boxes.

- **Crescent:** Attach `docs/refs/art-pack/01-crescent-v1.1-turnaround.png` + `docs/refs/meshy-tpose/01-crescent-tpose.png`
- **Kanon:** Attach `docs/refs/art-pack/07-kanon-v1.0-locked.jpg` + `docs/refs/meshy-tpose/02-kanon-tpose.png` *(keep the bank-shot rail on the anatomical right forearm ONLY)*
- **Zippora:** Attach `docs/refs/art-pack/08-zippora-sheet.png` + `docs/refs/meshy-tpose/03-zippora-tpose.png`
- **Hector:** Attach `docs/refs/art-pack/09-hector-sheet.png` + `docs/refs/meshy-tpose/04-hector-tpose.png`
- **Tyra:** Attach `docs/refs/art-pack/10a-tyra-sheet.png` + `docs/refs/meshy-tpose/05-tyra-tpose.png`
