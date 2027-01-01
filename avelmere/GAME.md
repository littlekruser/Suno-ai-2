# GAME.md — 2D Open World RPG (Ultima Online-inspired, single player)

You are helping me build a 2D open-world RPG in Godot 4 (GDScript). I do not code; explain decisions in plain English, build in small playable milestones, run/headless-check the game after each change, and fix errors yourself before showing me. Keep this file updated as the design source of truth. Never delete my save data or design notes without asking.

## Core fantasy
Something like Ultima Online, but single player: a very large, highly detailed living world (crossing it in a straight line without stopping should take multiple minutes), use-based skills with no classes, deep resource gathering and crafting, NPCs with AI routines, taming, reputation, and towns that get to know you. Old-school RuneScape systems depth is the other reference point. No MMO/multiplayer for now; design so small co-op could be added later, but do not build networking yet.

## World
- Large contiguous map with multiple biomes/climates: coast, lake, river, temperate forest, elf forest, mountains, desert, swamp, frozen north, ashland/wilderness danger zone between settlements.
- Each biome has its own plant life and animals, roughly half of species found in only one or two biomes, always matching what you'd expect to live there.
- Detailed, not blank: roads, bridges, farms, ruins, mines, docks, landmarks, resource nodes placed where they make sense.
- Minimap showing the shrunken world with a player dot/icon at the exact mirrored location, plus a full map screen. Day/night cycle and weather.
- Ambient audio per biome: natural sounds of that region's plants/animals/environment, looping, crossfading as the player crosses regions, with day and night variations.

## Races and regions
Humanoid races, each primarily inhabiting its own region made of a few neighboring towns/cities, with a few families of other races mingled into each town (e.g. a dwarf family or two living in an orc town):
- Humans, Elves, Dwarves, Gnomes, Orcs, Undead, Lizardmen, Vampires
- A lost advanced race like the Dwemer from Elder Scrolls: builders of mechanical automatons that still roam their ruins; possibly mechanical/magic-powered automatons themselves. Their region is ruins + active automatons.
- Each race has a unique culture and vibe expressed in architecture, armor, weapons, clothing, furniture, and food.
- Each race has one unique advantage/proficiency and one unique disadvantage/struggle, shown in small text during character creation.

## Character creation
Pick race, sex, hairstyle, hair color, eye color, and occupation/specialization. Allocate extra skill points into chosen skills. Choose 2 unique unlocks (perks tied to race/occupation). Show racial advantage/disadvantage text on the race-pick screen.

## Skills (use-based, levels 1–99, no classes)
Combat (melee), Ranged, Defense, Mining, Smithing, Woodcutting, Fletching (bowmaking + arrows), Fishing, Cooking, Leatherworking, Taming, Herblore, Crafting. Skills level by doing. XP only from meaningful actions with diminishing returns on repeats; talking/menu actions grant zero XP (no spam leveling, ever).

## Resource gathering and refining (tiered, level-gated)
- Mining: copper/tin → iron → coal → silver → gold → mithril → adamant (extend tiers if sensible). Smelt ore into bars; smith weapons, armor, tools, and arrowheads per metal tier.
- Woodcutting: normal → oak → willow → maple → yew trees/logs. Fletching: tiered bows and arrows from log + arrowhead tiers.
- Fishing tiers → Cooking (food heals). Hunting/skinning → Leatherworking (leather armor tiers). Herbs → Herblore potions.
- Higher tiers unlock by skill level; better gear sells for more and performs better. Resource nodes deplete and respawn.

## Combat and equipment tiers
Real-time combat, melee and ranged (crafted bows/arrows must matter). Equipping higher-tier metal weapons/armor requires Attack/Defense (or relevant skill) levels, unlocking as you progress. Monsters scale by zone danger, drop loot/materials. Death penalty: respawn at last town, keep it forgiving.

## NPCs and AI
- Townsfolk with daily routines/jobs who move around and do their own thing: shopkeepers, smiths, farmers, guards, quest givers, wanderers.
- Shops: buy/sell through clerk NPCs appropriate to each shop; prices shift with reputation.
- Quests from NPCs in likely places, with rewards shown before accepting: XP, gold, reputation, items, skill XP, or skill books. Completing quests affects relationship with that race/faction/region.
- Skill books unlock knowledge for a skill: upgrades relevant to that skill or better prices for items crafted with it.
- Companions: hireable humanoid followers plus tamed beasts (wolves, boars, bears, mountain lions, stranger biome beasts) who follow and fight; Taming skill gates which beasts you can tame; stables to swap/heal companions.

## Reputation
Separate reputation tracks for each town, each race/people, and each faction. Helping, harming, trading, and questing shift the relevant tracks. Reputation affects prices, greetings, guard hostility, quest availability, and companion recruitment. Towns get to know you over time (Fable-inspired).

## Economy and storage
Gold, bank/storage in towns, inventory with weight or slots, equipment screen, item tooltips showing tier/requirements.

## Controls and platform
Desktop: WASD/arrows, interact, attack, menus, zoom. Phone (Android): virtual joystick + tap-to-move/interact, large readable UI text, fullscreen toggle, UI text-size setting. Autosave + manual save; character, skills, inventory, reputation, companions persist between sessions. New-game reset only with confirmation.

## Build order (milestones, each playable)
1. Map, movement, camera, minimap, day/night, one town, save/load.
2. Gathering tiers (mining/woodcutting/fishing) + inventory.
3. Refining/crafting chains (smelt/smith, fletch, cook, leatherwork) + shops/bank.
4. Combat, monsters, equipment tier requirements, death/respawn.
5. NPC routines, quests, reputation tracks.
6. Taming + companions + stables.
7. Remaining races/regions/biomes, ambient audio per biome day/night, character creation depth.
8. Polish: UI readability, fullscreen, balance pass, anti-exploit audit.

## Rules for the agent
- Plain-English explanations; I make design decisions, you write code.
- Small changes, tested each time; report what changed and how to try it.
- Ask before deleting files, saves, or design content. No multiplayer, no monetization, no external accounts.
- If a system would take very long, propose a simpler version that keeps the feel, and note the deferred part here.

---

## Progress log (kept up to date by the agent)

### Milestone 1: map, movement, camera, minimap, day/night, one town, save/load - BUILT (version 0.1)
What is in:
- One continuous world of 1024 x 1024 tiles, with all ten biomes laid out as land: coast, lake, rivers, plains, temperate forest, elf forest, mountains, frozen north, desert, swamp, ashlands. Walking straight across takes about 3 minutes with no obstacles.
- Roads and bridges join the town to landmarks in every region. Ruins, a mine, camps, an oasis, a stone circle and piers are scenery for now.
- The starting town: 13 buildings you can walk into (roof lifts away), plaza, market stalls, farms, lake dock.
- Walking by keyboard, touch joystick or tap/click-to-walk. Zoom. Minimap and full map with the dot at your exact spot.
- Day and night (1 real second = 1 game minute, so a day is 24 minutes), lamps, hearths and glowing things at night.
- Save: one slot, autosave every minute, on entering town, on sleeping and on leaving; a backup of the previous save; New Game asks first.
- Settings: text size (3 steps), fullscreen. Signposts can be read, beds can be slept in.

Choices the agent made that the designer can change (all easy to change):
- All names are placeholders: Avelmere, Merewater, Silverglade, Deepdelve Mine, Frosthold Ruins, Northwatch Camp, The Brass Ruins, Sunwell Oasis, Gloomfen Camp, Southport Pier, and the shop names.
- Walking speed (5 tiles a second), day length, and the look of the default hero.
- Deep and shallow water both block you. Swamp pools slow you down.

Left for later, on purpose:
- No people or animals yet (people in milestone 5, animals in 4 and 6). Shop buildings are open but empty of service (milestone 3).
- Hero looks the same for everyone until character creation (milestone 7).
- No sound yet (milestone 7). No weather yet: the brief lists it under World but not in a milestone; suggested for milestone 7 with the biome sounds.
- Towns for the other races (milestone 7). Their regions exist as wilderness.
- The phone version runs in the browser. An installable Android app is not built yet.
