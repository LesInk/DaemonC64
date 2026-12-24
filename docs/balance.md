# Game balance review and tuning plan

This review records the build immediately before the balance pass. The findings,
experiments and proposed numbers below are a baseline for comparison. See
[controls](controls.md), [equipment](equipment.md) and [combat](cavern-combat.md)
for the playable rules. The agreed death rule is that **all surviving monsters
heal to full on the player's return after death**, anywhere on the dungeon
floor. The final encounter resets in full, including its guards.

The [v0.05 review](release-0.05.md) adds three-seed supply and shop trials,
revised drop odds and playable difficulty settings. The trials below
document the earlier tuning decisions, including the original odds.

The [complete campaign runs](campaign-runs.md) follow fresh Normal
characters from the title to victory using ordinary purchases, drops
and level-ups. They include travel and recovery after defeat.

## Implemented in the working build

The following changes apply to **Normal**. The review and original
measurements below remain available as the baseline.

- [Travel and defeat](depths.md) now distinguish a voluntary shopping
  trip from defeat. **Return** after defeat costs one tenth of the wallet,
  rounded down. All survivors on a regular floor recover their maximum
  HP on descent, in batches of 16 IDs. A dead enemy stays dead. On
  floor 16 all twelve guards and all three phases return. The knight
  keeps gear and progression. Use `--dev` for the old test shortcuts.
- All seven damage rows in the proposed table are live. Armor and
  resistance limits include unique defensive powers. A hit that gets
  through the ward restarts the regeneration count. The strongest ward
  by capacity wins. [Equipment](equipment.md) lists the new capacities.
- XP scales with size and depth. The first fifteen floors now offer
  32,853 ordinary XP plus 3,088 extra from elites, or 35,941 total.
  The level cap remains 32. Eight elites on each floor from 4 to
  15 combine double health, faster recovery and a quarter less physical
  damage, with the reduction rounded down. Their triple award can cross
  multiple thresholds. Each rolls at least uncommon gear, epic from
  floor 9. Any gear drop still needs a free 2x2 patch.
- [Elite traits](depths.md#elite-monsters) appear twice each per floor.
  Burning leaves flames, Vampiric heals from actual melee damage,
  Explosive fires a delayed burst on death and Enchanted shoots a
  three-fireball spread. Hover for the trait and species together.
  A shield charges one physical block every eight active seconds.
- The [loot table](equipment.md#rarity-by-floor) now has 128 outcomes.
  Deep mythic and unique odds are 3/128 and 1/128. Loose equipment uses
  ten classes and half the previous frequency. The 1,000-gold jackpot
  is limited to large ordinary monsters on floors 15 and 16. Elites
  roll gear instead. Stock stays fixed on repeat visits from the same
  floor. Routine purchases stop at legendary. Supplies scale with depth.
- [The six skills](controls.md#powers) include slower Bolt, aimed Twin,
  Fan at 10 MP and 10 damage per ray, a three-second Cross cooldown, Frost and a stunning
  Nova. Right-click strikes an adjacent monster even at full mana.
  Frost suppresses ground damage and eruptions for a second. Existing
  flame tiles remain visible until expiry.
- [Cindermaw](depths.md#floor-16) has three 160 HP phases. Kill both
  giants to break the shield. The core flashes before attacks and turns
  blue between phases. Each windup uses a shared half-second cue.
  Eruptions check the knight's earlier position. The boss takes one
  quarter of physical projectile damage, half of fire and arcane
  damage and full melee damage. Round up each individual hit.
  Before adding the scales, a level 22 Twin trial won in roughly
  11 seconds on NTSC. The scales make a close approach worthwhile.
- During generation the playfield stays black through the font changes and
  first redraw. The regression checks the pixels between the two splits.
  Busy combat frames can defer casting or part of a missile group to
  preserve player movement, display publication and audio.

Mana recovery now scales by roughly the same amount of real time on
both video standards. At 64 INT, the pre-Haste interval fell from 14
to 10 NTSC ticks, compared with 9 PAL ticks. The tests below cover
controlled loadouts and a seeded progression run. The [release trials](release-0.05.md) also sample field supplies and paid
restocking. Human campaign playtesting remains open.

### Full-health trials after tuning

Run `python tools/stress.py --tier dungeon --check-balance --model both`.
The [host script](../tools/balance_reference.py) starts each fight with
a fresh arena, twelve guards, full resources and a staged loadout. The
starter and stationary tests hold Bolt. The idle knight never fires.
Active builds track nearby enemies, then the giants, then the boss.
The warrior uses a unique sword and right-click melee. The test finds
a path around occupied squares to get within striking range, sending
one movement input at a time. The mage trials use Fan. The other active trials use Twin. Haste repeats the
ranger build with a unique helmet in place of the epic helmet. The
level 22 builds all wear legendary armor. Active characters try to
leave eruptions and drink from four health and four mana bottles.
During combat the test changes only inputs. The game calculates
every hit and the result. Times are active emulated seconds. A 75-second cutoff counts as unresolved.

| Level | Trial | NTSC | PAL |
| ---: | --- | --- | --- |
| 1 | Starter | Loss in 2.6 s, P1, 160 boss HP | Loss in 3.0 s, P1, 160 boss HP |
| 5 | Novice | Loss in 2.6 s, P1, 160 boss HP | Loss in 3.0 s, P1, 160 boss HP |
| 10 | Poor | Loss in 2.4 s, P1, 160 boss HP | Loss in 2.9 s, P1, 160 boss HP |
| 15 | Mage | Loss in 28.1 s, P3, 110 boss HP | Loss in 30.5 s, P3, 110 boss HP |
| 18 | Scout | Loss in 25.5 s, P3, 95 boss HP | Loss in 27.9 s, P3, 80 boss HP |
| 20 | Idle | Loss in 7.7 s, P1, 160 boss HP | Loss in 9.0 s, P1, 160 boss HP |
| 20 | Stationary | Loss in 8.7 s, P1, 160 boss HP | Loss in 9.0 s, P1, 160 boss HP |
| 22 | Ranger | Win in 31.8 s, 36 HP left | Win in 35.8 s, 27 HP left |
| 22 | Balanced | Win in 33.4 s, 28 HP left | Win in 30.6 s, 25 HP left |
| 22 | Warrior | Win in 34.9 s, 41 HP left | Win in 42.2 s, 40 HP left |
| 22 | Haste | Win in 22.0 s, 30 HP left | Win in 25.7 s, 24 HP left |
| 22 | Mage | Win in 27.1 s, 28 HP left | Win in 31.9 s, 32 HP left |
| 25 | Tank | Win in 22.7 s, 36 HP left | Win in 26.0 s, 34 HP left |
| 30 | Veteran | Win in 20.0 s, 28 HP left | Win in 23.3 s, 32 HP left |
| 32 | Exceptional | Win in 17.6 s, 36 HP left | Win in 20.4 s, 31 HP left |

| VICE 3.8 trials | Frames | Peak work cycles | With allowance | Reserve | Misses | Late splits |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| NTSC | 21,023 | 13,867 | 15,147 | 11.40% | 0 | 0 |
| PAL | 19,895 | 13,909 | 15,189 | 22.73% | 0 | 0 |

**Interpretation.** In these trials the active level 22 ranger, warrior
and balanced builds finished in 30.6-42.2 seconds, close to the target on
both systems. The mage finished in 27.1 seconds on NTSC and 31.9 on PAL.
The ranger used all four mana bottles on each machine. Changing only the helmet to
Haste left one on NTSC and all four on PAL. Standing still and holding
Bolt at level 20 lost on both machines. The level 18 scout reached
the final phase on each, but ran out of supplies.

A passing suite requires the passive trials to lose, at least one
active victory, clean actor lists, intact memory guards and the regular
frame budget. A passing suite does not imply that every build wins.
The exact outcome can vary with timer-dependent scheduling. Compare
the recorded runs with the original Bolt trials below.

### Five builds at six levels

Run `python tools/stress.py --tier dungeon --check-builds --model both`.
Each row uses one equipment set at the character's own level. Everyone
wears common items at level 5 and uncommon items at level 10. Level 15
uses a mix of uncommon, epic and rare. At 20 and above, the armor
becomes legendary. The warrior uses melee, the mage casts Fan and the
other three use Twin. All start with four bottles of each kind.

| Build | STR | INT | DEX | CON |
| --- | ---: | ---: | ---: | ---: |
| Warrior | 2 | 0 | 1 | 2 |
| Ranger | 0 | 1 | 2 | 2 |
| Mage | 0 | 2 | 1 | 2 |
| Tank | 1 | 0 | 1 | 3 |
| Balanced | 1 | 1 | 1 | 1 |

These are points per level. Balanced rotates the fifth point across the
four attributes. The tank puts any overflow above the CON cap into STR.
Each cell below gives NTSC followed by PAL. Numbers are active seconds
to victory. A loss is a single defeated attempt.

| Level | Warrior | Ranger | Mage | Tank | Balanced |
| ---: | --- | --- | --- | --- | --- |
| 5 | Loss / Loss | Loss / Loss | Loss / Loss | Loss / Loss | Loss / Loss |
| 10 | Loss / Loss | Loss / Loss | Loss / Loss | Loss / Loss | Loss / Loss |
| 15 | Loss / Loss | Loss / Loss | Loss / Loss | Loss / Loss | Loss / Loss |
| 20 | 36.4 / Loss | 35.9 / 35.8 | 27.0 / 32.8 | Loss / 65.5 | 34.4 / 30.5 |
| 25 | 33.4 / 40.3 | 20.0 / 23.3 | 24.7 / 31.4 | 44.2 / 43.1 | 20.0 / 23.3 |
| 30 | 30.9 / 37.1 | 20.0 / 23.3 | 26.7 / 30.0 | 30.2 / 30.7 | 19.4 / 23.3 |

| VICE 3.8 trials | Frames | Peak work cycles | With allowance | Reserve | Misses | Late splits |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| NTSC | 48,540 | 13,801 | 15,081 | 11.78% | 0 | 0 |
| PAL | 45,996 | 13,838 | 15,118 | 23.09% | 0 | 0 |

All five builds lost at level 15 and won at levels 25 and 30. Level
20 was the closest split. The warrior lost on PAL, and the tank lost
on NTSC. Both won on the other system. A previous level 30 warrior
attempt failed because the driver kept trying to move through the
boss to reach the last guard. Routing the knight around the boss fixed
that test without changing movement in the game.

### From the first floor to the final fight

Run `python tools/stress.py --tier dungeon --check-campaign 48 --model both`.
Use 1 to 128 for a different number of kills per floor. Omitting the
number selects 48. The [test](../tools/campaign_reference.py) uses
seed `$4213` and samples distinct monster IDs on each of the 15
ordinary floors. The C64 generates each floor, handles each death,
awards XP, rolls drops and checks whether a 2x2 item fits. The test
checks each XP award, the level and the carried equipment after each
descent, including entry into the arena.

To isolate progression, the host stages lethal hits with the knight
protected, issues stair commands and assigns earned points evenly.
It equips the highest rarity successfully placed in each compatible
slot, preferring the higher item level on a tie. This assumes perfect
collection. It skips loose gear, trading, travel time and the cost of
surviving the first 15 floors. The knight starts the live arena fight
with full resources and four bottles of each kind, using the same
Twin tactic as the balanced trial. These results measure how strong
a character can become under those assumptions.

| Kills per floor | Levels after 5, 10, 15 | Total XP | Gear placed / rolled | NTSC | PAL |
| ---: | --- | ---: | ---: | --- | --- |
| 24 | 6, 13, 17 | 3,452 | 108 / 108 | Loss in phase 3, 90 boss HP | Loss in phase 3, 40 boss HP |
| 48 | 10, 17, 22 | 7,053 | 204 / 210 | Win in 19.7 s, 26 HP left | Win in 23.2 s, 35 HP left |
| 80 | 12, 21, 26 | 11,619 | 352 / 365 | Win in 19.4 s, 38 HP left | Win in 22.6 s, 24 HP left |

The three samples use the same map seed with a different set of
victims for each kill count. Each sample produced identical XP and
equipment on both machines. The 48-kill sample included
19 elites. Nine legendary drops made it to the ground, filling seven
equipment slots by the arena. The other four
slots held rare items. That exceeds the tuning target of one or two
legendary pieces. At 80 kills per floor the character added a unique
item but won at nearly the same speed. At 24 kills the knight wore
four legendary pieces, without any legendary armor, and lost.

Keep the three 160 HP phases for now. Compare actual pickups and
remaining bottles across several human runs before raising boss HP.
If players routinely enter with seven legendary pieces, revisit their
frequency on floors 11-15 first. The controlled level 22 builds already
give a substantially longer fight with a single legendary item.

Across all six progression runs the game missed no frames or display
splits. Minimum reserve was 12.35% on NTSC and 23.78% on PAL after
the timing allowance. The campaign test also exposed an elite loot bug.
A roll already above the minimum could be mistaken for a single tile.
The gear test now checks a natural mythic drop as well as an upgraded
common roll.

### Timing of the balance build

**With full-item rarity colors**, the [gameplay](cavern-combat.md),
[equipment](equipment.md), [floor](depths.md) and campaign tests covered
55,122 frames across NTSC and PAL. The campaign sample used 48 kills
per floor. All eight runs passed with zero missed frames and zero late display splits.
The lowest reserve after the 1,280-cycle allowance was 10.51% on
NTSC and 22.30% on PAL.

**Before the change to floor items**, the broader test included
additional boss trials and campaign samples.

The stock-speed [gameplay check](cavern-combat.md), accelerated
[gear](equipment.md) and [floor](depths.md) tests, both sets of
boss trials and the three campaign samples cover eight runs per
video standard. All 16 VICE 3.8 runs used the same playable PRG for
their respective standard. Across 218,856 measured frames there were
zero misses and zero late display splits. After the 1,280-cycle
allowance, the lowest reserve was 11.40% on NTSC and 22.73% on PAL.
These measurements cover the tested scenarios. The long block-out
benchmark is a separate workload.

## Findings

The early dungeon can be dangerous. Good equipment eventually removes most
incoming damage, and a single aimed power can finish the last fight before
the guards matter. Prioritize progression, encounter design and balance
before expanding content. Reward exploration without requiring a full clear.
A good build should feel powerful, and the final victory should still take skill.

### Full-health Cindermaw trials before tuning

These were controlled VICE 3.8 experiments with staged attributes and gear.
Each started on floor 16 with 160 boss HP and 12 living guards. The knight
stepped down once and held Bolt without dodging or drinking health potions.
The times are active emulated seconds. These trials isolate combat and do
not measure the probability of obtaining the equipment during a campaign.

| Character | Equipment | NTSC time | HP left | Result |
| --- | --- | ---: | ---: | --- |
| 1 | None | 5.65 s | 0/20 | Defeat |
| 1 | Common crossbow | 5.65 s | 0/20 | Defeat |
| 5 | Common crossbow | 5.63 s | 0/22 | Defeat |
| 5 | Common crossbow, two mana potions | 5.00 s | 6/22 | Victory |
| 12 | All common | 3.68 s | 21/26 | Victory |
| 20 | Uncommon, epic and rare | 2.47 s | 35/36 | Victory |

Stepping right instead produced a level 1 NTSC victory with a common
crossbow, two mana potions and 1 HP left. That setup lost on PAL. Level 5
could win on both systems. The level 12 knight won in 2.76 seconds with
all 12 guards alive. Level 20 won in 1.84 seconds. A temporary emulator
experiment raised boss HP to 190 and reduced NTSC Bolt frequency by one
third. The level 20 knight still won in 3.18 seconds. Change the encounter
itself. The original victory regression set boss HP to four for its last
shot and only verified the transition to victory.

## Progression

Keep the exponential XP targets for now. The first 15 floors offered
32,640 total XP for killing every monster once. Level 32 costs 27,050 XP.
Estimates assume a representative mix of the three sizes on each floor.

| Average kills per floor | After 5 | After 10 | Entering 16 |
| ---: | ---: | ---: | ---: |
| 15 | 4 | 9 | 14 |
| 30 | 7 | 13 | 18 |
| 50 | 9 | 17 | 21 |
| 75 | 12 | 19 | 24 |
| 100 | 13 | 21 | 26 |
| 150 | 16 | 24 | 29 |
| 255 | 19 | 28 | 32 |

| Style | Final level | Intended challenge |
| --- | ---: | --- |
| Speedrunner | 14-17 | Extremely difficult |
| Casual explorer | 18-20 | Difficult but achievable |
| Normal player | 21-24 | Challenging and rewarding |
| Thorough explorer | 25-28 | Comfortable with good equipment |
| Completionist | 29-32 | Powerful and well deserved |

Tune the boss for level 22 with mostly epic and rare equipment and perhaps
one or two legendary or better items. Reward dangerous enemies more fairly.

| Floor 15 size | HP | Old XP | Proposed XP |
| --- | ---: | ---: | ---: |
| 1x1 | 18 | 15 | 10 |
| 2x2 | 38 | 16 | 21 |
| 3x3 | 66 | 18 | 40 |

Interpolate linearly from 1, 2 and 4 XP on floor 1. Rounding each award
gives 32,853 XP for a full clear, close to the previous total.

## Enemy strength

Keep current HP scaling initially. Test damage progression before raising HP.

| Damage before mitigation | 1-4 | 5-8 | 9-12 | 13-16 |
| --- | ---: | ---: | ---: | ---: |
| Small melee | 1 | 2 | 3 | 4 |
| Medium melee | 2 | 3 | 5 | 7 |
| Large melee | 5 | 7 | 10 | 13 |
| Arrow or bullet | 2 | 3 | 5 | 7 |
| Fireball | 4 | 6 | 9 | 12 |
| Fire cone | 3 | 4 | 6 | 8 |
| Burning ground | 4 | 5 | 7 | 9 |

There are already 24 regular species and 16 tactical behaviors. Introduce
occasional elites from floor 4 onward using existing shapes with new
colors and effects. Aim for twice normal health, triple XP and a guaranteed
better loot roll on selected encounters.

| Elite | Ability |
| --- | --- |
| Frenzied | Moves or attacks more often |
| Armored | Extra physical protection |
| Burning | Leaves temporary fire |
| Vampiric | Heals on damaging the knight |
| Explosive | Detonates shortly after death |
| Enchanted | Fires extra projectiles |

## Defenses

The level 20 test knight had 36 HP, 6 defense, 23 fire resistance and
132 mana. A 12-damage fireball dealt one point before additional powers.
Standing idle for 12 seconds left 31/36 HP with all 12 guards and the
boss alive. Flat subtraction allowed ordinary equipment to erase danger.

| Defense | Recommendation |
| --- | --- |
| Armor | At most 60% physical reduction |
| Fire resistance | At most 70% fire reduction |
| Passive HP regeneration | Retain it, consider a short delay after damage |
| Legendary ward | Reduce 32-56 capacity to 12-24 |
| Mythic ward | Reduce 40-64 capacity to 16-32 |
| Unique defenses | Grant extra protection within an overall limit |
| Shields | Consider an occasional full block with a cooldown |

Use small lookup tables and integer arithmetic. Exceptional gear should
still leave a reason to dodge dangerous attacks.

## Skills and melee

| Original skill | Damage per hit | MP | Cooldown ticks | Theoretical casts/s NTSC |
| --- | ---: | ---: | ---: | ---: |
| Bolt | 4 | 5 | 8 | 7.50 |
| Twin | 5 | 8 | 16 | 3.75 |
| Fan | 5 | 12 | 32 | 1.88 |
| Cross | 7 | 16 | 32 | 1.88 |
| Diagonal | 8 | 18 | 64 | 0.94 |
| Nova | 10 | 24 | 128 | 0.47 |

The rates ignore mana and projectile availability. A ranged bonus benefits
Bolt up to 7.5 times per second. The level 12 knight who won with Bolt in
3.68 seconds died using Fan after 10.15 seconds despite two mana potions.
Cross protected for 30 of every 32 NTSC ticks with sufficient mana.

| Key | Power | Intended role and adjustment |
| --- | --- | --- |
| 1 | Bolt | Reliable single-target damage, slightly slower and inexpensive |
| 2 | Twin | Two precise aimed shots in quick succession |
| 3 | Fan | Wider close-range crowd control with stronger hits |
| 4 | Cross | Emergency guard for 0.5 s on a 3 s cooldown |
| 5 | Frost | Slow struck enemies and temporarily suppress fire |
| 6 | Nova | Emergency area damage with a stun or knockback |

Strength and swords deserve deliberate use. Left-click uses the selected
skill against enemies, Shift-left-click fires in place, right-click attacks
a monster in melee, and right-click on ground cancels movement. Preserve
the free melee fallback when low on mana.

## Equipment

| Tier | Old floors 15-16 | Proposed |
| --- | ---: | ---: |
| Common | 6.25% | 8% |
| Uncommon | 18.75% | 20% |
| Epic | 25% | 32% |
| Rare | 25% | 27% |
| Legendary | 12.5% | 10% |
| Mythic | 6.25% | 2% |
| Unique | 6.25% | 1% |

One quarter of deep rolls produced legendary or better gear. With 255
monsters and 27% gear rolls, a full floor 15 clear averaged 17 such drops
before placement failures, plus equipment already on the ground.
Make uniques memorable. Introduce legendary around floor 7, mythic around
11 and unique around 13. Reduce loose equipment in ordinary rooms, roll
all ten classes instead of just swords and shields, reward elites and
keep mythics and uniques out of routine shop stock.

## Economy

| Gold pile | Old chance per monster |
| ---: | ---: |
| 1 | 32% |
| 10 | 13% |
| 100 | 4.5% |
| 1,000 | 0.5% |

The old average was 11.12 gold per kill before placement failures and
sales. A floor 1 jackpot could buy 500 potions. Scale gold with depth and
monster size. Reserve 1,000 gold mainly for deep elites and special encounters.

| Supply | Old | Floor 1 | Floor 5 | Floor 10 | Floor 15 |
| --- | ---: | ---: | ---: | ---: | ---: |
| Health potion | 2 | 2 | 10 | 20 | 30 |
| Mana potion | 2 | 2 | 10 | 20 | 30 |
| Town scroll | 3 | 3 | 19 | 39 | 59 |

Keep equipment markups of 5-10 times resale value. Refresh stock on
reaching a new floor. Repeated town portals must not reroll the shop.

## Defeat and difficulty

Keep instant in-place resurrection with protection and the +/- travel
shortcuts for development. In Normal, death sends the player to town,
costs 10% of carried gold and preserves equipment, inventory, XP and
permanent attributes. Return at the current floor entrance. **Every
surviving monster heals to full on this return, even offscreen.** Ordinary
kills stay dead. Cindermaw and his entire guard reset after defeat.
A voluntary shopping trip preserves the live fight.

| Original proposal | Casual | Normal | Nightmare |
| --- | --- | --- | --- |
| Monster HP | 80% | 100% | 130% |
| Damage | 65% | 100% | 140% |
| Gold loss | None | 10% | 25% |
| Respawn | In place | Town | Town |
| Elites | Low | Normal | High |

The [current settings](controls.md#play-cavern-combat) keep the same
elite count and town return on all difficulties. The 6510 can use
shifts to adjust monster HP by a quarter and incoming damage by a
quarter or a half. The gold penalties follow the original proposal.

## Cindermaw

Aim for 30-60 seconds of active combat for a normally equipped level
20-24 knight. Use three 160 HP phases, 480 effective HP, with a one-byte
counter per phase. Keep twelve guards and mix avoidable shots with
persistent hazards. Warn before powerful attacks, leave escape lanes
and provide opportunities to retaliate.

1. **The Guardian.** Stationary boss, closing guards, aimed fireballs
   and fire rings. Two designated guards protect the boss until defeated.
2. **The Inferno.** A brief invulnerable transition, warnings near the
   knight 0.5 s before ignition, alternating cones and three-shot spreads.
   Defeated guards stay dead within an attempt. Require repositioning.
3. **The Enraged Demon.** Faster attacks, aggressive fire patterns,
   occasional radial bursts and visible pauses after major attacks.

| Suggested attack | Raw damage | Warning or interval |
| --- | ---: | --- |
| Fireball | 12 | 0.3 s |
| Heavy fireball | 20 | 0.7 s |
| Cone | 10 | 0.4 s |
| Ground eruption | 12 | 0.6 s |
| Standing in fire | 6 | Every 0.5 s |
| Melee | 16 | 0.4 s |

## Balance tests

Drive the playable PRG through the VICE monitor. Keep test logic on the
host. Exercise levels 5, 10, 15, 20, 25 and 30 for Warrior (STR, CON,
armor and melee), Ranger (DEX and bow), Mage (INT and spells), Tank
(CON, defense and regeneration) and Balanced (roughly equal attributes).

| Scenario | Initial target |
| --- | --- |
| Level 1, stationary | Defeat |
| Level 10, poor equipment | Very unlikely victory |
| Level 18, skilled player | Possible victory |
| Level 22, normal gear | Reasonable chance of victory |
| Level 25, good gear | Good chance of victory |
| Level 32, exceptional gear | Decisive victory |
| Idle under attack at any level | Eventual defeat |
| Normal boss fight | 30-60 seconds |
| All gameplay | Maintain existing frame and raster limits |

These are targets for automation and human playtesting. A deterministic
fixture measures a tactic and build, not human win probabilities.

## Original memory estimates and work order

At review time the game had 4,302 free bytes. The largest block was 1,973.

| Change | Estimated bytes |
| --- | ---: |
| Monster damage | 100-200 |
| XP rewards | 50-100 |
| Defense limits | 100-200 |
| Economy and rarity | 100-250 |
| Skills | 50-200 |
| Death penalties | 150-300 |
| Three-phase boss | 700-1,200 |
| Elites | 500-1,000 |
| Total | 1,750-3,450 |

These are estimates. Check the assembled layout, CPU and raster timing,
especially for new boss and elite logic. Build the test suite alongside
each stage. First tune combat, armor, resistance and XP. Then adjust the
economy, skills, Cindermaw and defeat. Add elites as space and timing allow.
