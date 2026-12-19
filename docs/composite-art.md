# Composite character artwork and object colors

The working sized-creature demo is saved at `577ce2a` on
`checkpoint/sized-creatures-demo` and `experiment/sized-creatures`.
The next track is `experiment/composite-art`.

## Corrected artwork requirement

A footprint describes one complete picture assembled from character tiles.
Repeating a small creature glyph across a larger rectangle was useful for
the footprint block-out, but does not satisfy the intended artwork.

| Object | Footprint | Intended picture | Initial color |
| --- | --- | --- | --- |
| Player | 2×2 | One knight, assembled from four component tiles | White |
| Small creature | 1×1 | One small creature | Per creature/type |
| Medium creature | 2×2 | One creature, assembled from four component tiles | Per creature/type |
| Large creature | 3×3 | One dragon or other large creature, assembled from nine component tiles | Green for the dragon |
| Gold / potion | 1×1 | One gold or potion icon | Per item/type |
| Sword | 2×2 | One sword spanning the four tiles | Gray |
| Shield | 2×2 | One shield spanning the four tiles | Brown |

For example, the four player tiles are the upper-left, upper-right,
lower-left, and lower-right parts of the same 16×16-pixel knight. The dragon
is a 24×24-pixel picture. A component tile can be reused where its pixels
fit, but a repeated complete miniature creature is not the intended result.

Color belongs to the actor or item. All its component tiles should retain
that color as it moves or scrolls. Color should be independent of collision
size and movement, so different instances or types can use different colors.

## Behavior to preserve

- The player remains 2×2; creatures retain their 1×1, 2×2, and 3×3 footprints.
- Actor positions still move on the 8×8 world grid.
- Treasure has a separate persistent layer. Covering a sword or shield must
  not erase its component tiles, quantity, or color; the correct portions
  reappear when the creature moves away.
- Whole-playfield camera movement remains smooth while header/HUD stay fixed.
- The native NTSC/PAL frame deadline remains a requirement. Any population,
  movement-cadence, latency, memory, or artwork restrictions introduced to
  meet it must be documented explicitly.
- Sprites remain the special-effect resource.

## Implementation status

These are the corrected requirements, not features already present in the
saved demo. No runtime/artwork changes have been made on this branch yet.
The approved demo still uses repeated placeholder glyphs.

The saved renderer precomputes all vertical combinations of only nine base
glyphs. Proper composite artwork needs more distinct component glyphs, and
per-object colors need an attribute path alongside the character data.
Consequently this needs a renderer/memory design change, rather than only
replacing the existing eight-byte pictures.

The next implementation must test component ordering and orientation,
complete silhouettes, actor/item colors, partial treasure coverage and
restoration, screen-edge clipping, and color handling across pixel-scroll
boundaries. Updated performance baselines should be accepted only after
both native-video-standard suites pass with the actual composite artwork
and color workload.
