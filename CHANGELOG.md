# Changelog

Each version lists Feature, Fix, and Changed. Tag notes and the GitHub release use the same groups.

## 1.1.0

### Feature
- **Where to get it panel**: Scrollable panel docked to the left of the BiS window grouping every piece by source—Dungeons (with boss level ranges from QuestieDB), Crafted (profession and skill), Drops, Quests, Vendors, Reputation, PvP, and already-worn items muted at the bottom. Each row shows the right-aligned upgrade percentage, cached auction house price for BoE items, and full item tooltip on hover.
- **Sources list settings**: New options group to toggle the sources panel, upgrade percentages, cached AH prices, worn items, and dungeon level ranges individually.
- **Docked filter panel**: Settings mirrored beside the BiS window—reputation skip, BoE only, level range toggle, upgrade mark toggle, levels-below slider, and score source selector.
- **Auction House upgrades window**: Lists top wearable BoE upgrades matching your filters with cached prices (DaylightMogul, Daylight UI, Auctionator) and live scan progress.
- **Upgrade marks on items**: Optional accent-colored top bar on item icons (bags, shops, mail, quest rewards, crafts, loot rolls) that beat what you wear.
- **Multiple scoring engines**: Built-in level-scaled stat curves (adapted from Sharpie's Gear Judge, CC BY 4.0), plus optional Pawn, Glowey's Gear, and Sharpie's Gear Judge integration when loaded.
- **Dual-wield comparison**: Evaluates dual one-handed weapon sets against two-handed weapons for specs that can dual wield.
- **Tooltip score block**: Shows spec, item score, equipped score, and percent change with modifier key setting (Always, Shift, Alt, Ctrl, Off) and individual line toggles under a dedicated Tooltip options category.
- **Extended item catalog**: Over 9,200 items filled from client data and wowsims Forever database, with runtime QuestieDB fallback.

### Fix
- **Random-enchant item scoring**: Full item hyperlinks (e.g. "of Agility", "of the Bandit") are now parsed properly in tooltips, bag upgrade marks, and external scorers so suffix stats are included instead of scoring base armor only.
- Fixed duplicate recipe names showing under crafted items in the sources panel when the recipe name matches the item name.
- Guarded dungeon level headers against showing `(0)` when NPC level data is missing.
- Prevented reputation-gated items from appearing when player reputation is insufficient.
- Fixed character model redraw spikes and debounced item info requests during catalog warming to eliminate generator lag.
- Ensured items requiring profession ranks you do not have are excluded.
- Handled missing client item cache misses gracefully by querying QuestieDB and client APIs on demand.

### Changed
- BiS window slot icon borders thinned to `1px` to match Daylight UI bag slots and the sources panel.
- Filter slider relabeled to "Levels below yours" to accurately reflect downward level band checks.
- Tooltip block styled with a subtle horizontal divider line and balanced padding.

## 1.0.2

### Fix
- CurseForge lists these Feature, Fix, and Changed notes.

## 1.0.1

### Changed
- Source lines on item tooltips show only while the BiS Check window is open.

## 1.0.0

### Feature
- Generates a Best-in-Slot set for your class, level, and spec, within the level range.
- The window lays the slots out around the character model, like the character sheet.
- Hover a slot for the quest, craft, vendor, reputation, or drop, with the zone, the NPC, and the drop chance.
- Crafted pieces show the profession, the rank, and whether the recipe comes from a trainer or a drop.
- Faction quests are marked [A] or [H].
