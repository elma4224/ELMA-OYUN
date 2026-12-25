# Product

<!-- impeccable:product-schema 1 -->

## Platform

desktop

Not one of the web/ios/android values: this is a PC game built in Godot 4.8 (GDScript, Forward+), meant for Steam on Windows (a Linux build also exists). UI is Godot Control nodes rendered in-engine, driven by mouse and keyboard only, at a 1280x720 base resolution that scales to 1080p/1440p. Phones were dropped by the owner.

## Users

Two overlapping groups, both confirmed by the owner:
- Players who want a calm game to unwind with in the evening (cozy simulator audience).
- Players who enjoy growing numbers, upgrades and automation (incremental / light-factory audience).

The game starts calm and hands-on; collecting, sorting and finally cracking can be automated late. Single-player only.

## Product Purpose

Title: **Jeot Kırıcı** (game and window name; the repo and the build files keep the old "Elma Oyun" / `ElmaOyun`).

The player is alone on the small survey ship **Eklips**, which is struck by a stone and comes down on a small moon inside a belt of stones (a 49-second opening film shows it). They fly a small drone out between the boulders and bring rocks home, split them, dig the crystal out and clean it by hand at a workbench, keep or sell the stones and let the ship grow into a station. Purple visitors dock, look, say little. The belt is what is left of their planet Zuva; its people hid their memories in the stones when the land was taken from them. Whoever sells those stones sells somebody's memories. In the end the way home opens, and the player goes or stays. Both endings are right.

Target length: 20-25 hours.

The full design, with the owner's decisions marked, is `docs/oyun-plani.md` (Turkish).

## Positioning

A tactile geode-cracking loop, where every tool has exactly one job, combined with a story about other people's memories, in a workshop the player walks around and expands. Genre neighbours: Astroneer (for the chunky, friendly look), SCRAPSCRAP, Potato Please, Scritchy Scratchy, Moon Sweepers. It must be original, not a recreation of any of them.

## Operating Context

- One human, the player: a sturdy astronaut in a clean technical suit, one of four people chosen at the start with a suit colour and a typed name. Looks only, never an advantage.
- Seen from behind the shoulder while walking, through the player's own eyes at the workbench; V switches at any time. A ground plan for docking new rooms on a grid.
- Ways to get rocks: the player flies the drone (scanner, claws, cage), mends it when it breaks, fits better parts by hand; with a pilot card drones fly by themselves. Ways to crack: by hand, very late a laser platform that is never as clean as the hand.
- Everything the player looks up is on a tablet the character holds up (Tab): log, orders, tools, visitors, words, memories, stones, keys. Each page has its own key. The keys that work right now are always written on the screen.
- A guest of the story is seen outside in a short film before they come in; the first film only shows somebody watching from a hill.
- Research: 24 cards in three branches (tools, collecting, visitors) that meet in the gate home.
- Upkeep is light: power (burn quartz) and an air filter. Nothing is lost when they run out.
- Long sessions on a PC monitor; text is large and calm.

## Capabilities and Constraints

- Engine: Godot 4.8-stable, GDScript. The owner is non-technical; Claude writes all code and makes all art, sound and music with scripts in `tools/`.
- Language: Turkish. English is planned, not started; layouts must survive longer words.
- 3D art: scripted in Blender, baked to `.glb`. The visitors, the player's suit and hands are sculpted with signed distance functions, the player's four heads are shaped from a CC0 human base (`tools/people`). Pictures in the menus are printed from the same models.
- Music: original pieces played with free recordings (CC0 / CC BY, listed in `assets/audio/KAYNAKLAR.md`). Nothing is quoted from films.
- Not decided: price, release date.

## Brand Commitments

- Cream station panels, navy space and ink, brick-orange tools. No pure white, no pure black, no neon; light blue only as a rare accent.
- Visitors are plain purple, elegant and clearly not human, never robotic.
- Menus look like a printed parts catalogue and a logbook: cream stock, navy ink, large type, a second plate in orange that never sits perfectly.
- Memory cards look like linocuts in few colours.
- Nothing may look or read as if a machine had filled it in: short concrete sentences, no stock layouts, no filler props.

## Evidence on Hand

- A playable build on the repo's `son-surum` page. No reviews, sales data or press exist. Do not fabricate any.

## Product Principles

1. Tactile first: cracking a geode by hand should feel good every single time, at hour 1 and hour 12.
2. Calm surface, deep systems: nothing is demanded, but the station rewards a look now and then.
3. The memories matter: every humming stone belonged to someone.
4. Trust is slow and cannot be bought.
5. The station is home, until it isn't: leaving and staying are both real choices.
6. Respect the player's eyes and time: long sessions, readable UI, no manipulative loops.
