# Composite character artwork and object colors

The working sized-creature demo is saved at `577ce2a` on
`checkpoint/sized-creatures-demo` and `experiment/sized-creatures`.
The next track is `experiment/composite-art`.

**Work in progress:** the actual component art and per-instance colors are
implemented, but the richer renderer currently fails the native-frame
performance gate. It is not an accepted replacement for the checkpoint.
No passing composite-art timing baseline has been recorded.
With three creatures, four items and eight effects, the 600-frame diagonal
test passes the functional checks on both models. It covers the 144
playfield scanlines, eight phase/bank probes and HUD decompression.
Timing still fails. NTSC missed 74 frames with 36 late publications. PAL
missed 9 frames with 5 late publications. See
`build/stress/fringe-diag/{ntsc,pal}/results.json`. This targeted run
does not establish full-suite acceptance.

Earlier repeated-tile
and wrong-color negative controls were rejected, but need rerunning on the
final implementation. The six original benchmark PRGs still match their
accepted SHA-256 hashes after the latest changes.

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

## World population and visible records

The world must support many creatures of all three footprint sizes even
when they are outside the viewport. The current three-creature benchmark
and eight actor/item color records are a renderer workload, not a game
population limit. The world creature pool and visible render list must be
separate when this renderer is integrated into gameplay.

The intended population is weighted toward 1x1 and 2x2 creatures, with
2x2 creatures more common than 3x3 creatures. Large creatures are a supported
minority, not the dominant workload. Stress coverage should still exercise
their worst-case movement, overlap, culling, and reentry costs.

World records retain stable entity IDs, size/shape, coordinates, color,
health, and behavior state. Leaving the screen must not despawn a creature,
remove its collision footprint, lose its state, or consume a hardware
sprite slot. Rendering considers footprint/viewport intersection, including
large creatures whose origin is just outside the viewport. Simulation work
needs its own measured budget and scheduling policy; culling drawing must
not implicitly freeze or reset gameplay.

Add a separate many-entity stress scenario: creatures move and collide off
screen, the camera reveals the same entity IDs/state, and visible render
slots can be reassigned without stale glyphs, colors, or treasure damage.
This pool/culling integration is not implemented by the current art test.

## Run the implemented artwork mode

```powershell
python tools/stress.py --tier sized --composite-art --model ntsc --visible
```

The `--composite-art` flag is essential. Omitting it runs the preserved
repeated-placeholder demo. Use `--model both` for NTSC and PAL validation.

![The actual component artwork, enlarged](images/composite-art.png)

The runtime now draws a four-tile white knight, a small goblin, a four-tile
skeleton, and a nine-tile green dragon. Gold and potions use one tile;
the gray sword and brown shield each occupy a four-tile picture. Empty
component tiles and useful shared pieces are allowed; the objects are
complete silhouettes, not repeated miniature pictures.

Colors are stored per instance in `g_actor_color` and `g_item_color`, apart
from the artwork and collision sizes. Assembly callers can use
`composite_set_actor_color` or `composite_set_item_color` with index X and
color A; these invalidate prepared views. The scripted test checks the
initial per-instance colors and the rendered color attributes.

## Workload and deliberate changes

The initial richer-art workload is **one player, three creatures (one of
each size), four items, and eight independent effects**. This is smaller than the approved
placeholder benchmark's eight creatures, sixteen items, and sixteen
effects. It establishes the actual-art/color workload; it does not certify
the old population with the richer artwork. The earlier binaries remain
available unchanged.

The player still steps once every eight video frames; each creature takes
one turn every 32 frames, with turns staggered. Actor presentation is about
two frames behind logical movement when deadlines are met. The camera is
scheduled to advance one pixel per native video frame in scrolling scenarios;
the current timing failures mean it does not yet sustain that cadence.

Decorative UI service is deliberately slower: one HUD piece every eight
frames, a complete eight-piece service cycle every 64 frames, and the
minimap marker every 64 frames. Skill selection and header counters can
lag by up to seven frames. These are UI scheduling changes, not slower
camera updates.

The test places ground items in nonoverlapping footprints. Arbitrary
item-on-item stacking is not covered by this prototype's atlas. Actor/item
overlap is supported and tested. Production spawning, combat, physical
input, animated art frames, and larger populations remain integration work.

## Renderer and verification

The asset generator splits complete pictures into 25 distinct 8x8 component
glyphs. A geometry-derived atlas contains 235 possible vertical pairs for
these shapes and layer rules, with all eight pixel phases precomputed.
Full fonts are distributed across two VIC banks. Screen matrices and
per-object color programs are cached by view, with explicit dirty metadata
for world changes. Six color-program buffers and a twelve-frame camera
lookahead attempt to prepare upcoming views. Four screen matrices are
prepared in bounded row batches. This scheduling still needs work:
consecutive boundaries can exceed the frame budget. Whole-rectangle painting
avoids repairing each internal vertical edge twice. Reset-only HUD compression
frees space for two color buffers; it adds no decompression to frame work.

The top text and bitmap HUD stay fixed. Raster scheduling and the bank
switch occur around the header's last scanline. Tests check the fixed
header and all 144 playfield scanlines outside active sprite bounds.
Eight additional publication probes check every pixel phase, both font
banks, the active matrix, and its corresponding object colors.

The reference model checks the complete composed world, each component's
position, footprint collisions, treasure records and restoration, colors,
effects, and the displayed snapshot generation. The color IRQ's cost is
included in timing: if it already interrupted the measured work it is not
added twice; otherwise a conservative instruction bound covers the pending
color commit. The usual 1,280-cycle tail allowance and 10% reserve gate remain.

When the camera is vertically aligned, a 1?1, 2?2 or 3?3 picture occupies
exactly one, two or three color rows. During vertical movement the upper
edge enters the previous row. The color program skips that extra row at
phase zero. It erases with the last drawn phase and paints with the new
one, including fine scroll steps that reuse the same screen matrix.
The reference model projects the picture's pixel bounds onto character
cells to detect extra color above the art.

Color attributes have character-cell granularity. At a sub-character
boundary shared by differently colored objects, the cell uses the last
painted object's color. This can tint a narrow edge of its neighbor during
vertical scrolling; independent per-pixel foreground colors are not claimed.

The deliberate-failure switches `--repeat-composite` and
`--wrong-composite-color` must be rejected, protecting the two corrected
requirements specifically. The long `--full` acceptance profile remains
pending.
