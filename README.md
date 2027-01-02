# Valixx's BiS Check

Daylight UI plugin. `/bis` opens a character window with the slots around the model, like the character sheet. Generate fills it with gear for your class, level, and spec, within the level range (3 by default).

![Valixx's BiS Check](Screenshots/banner.png)

While the window is open, item tooltips show the quest, craft, vendor, reputation, or drop, with the dungeon or zone, the NPC, and the drop chance when QuestieDB is installed.

![Character window](Media/window.jpg)

Quest, craft, vendor, drop, and reputation links come from the [wowsims Forever database](https://github.com/wowsims/forever) (MIT). Names and drop chances are read in game from QuestieDB.

BiS Check Score uses leveling weights from [Sharpie's Gear Judge](https://sharpiesgearjudge.web.app) by Supersharpie, licensed [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The curves are changed: each score uses the solo-leveling weights for the player's level, and level 60 uses that spec's level-60 profile. Talent hooks, hit caps, gear-point blends, and the level 50-59 raid drift are not applied.

## Requirements

- Daylight UI, API 1.32
- QuestieDB for drop sources
- WoW: Forever, interface `16001`, `16002`

## Install

1. Install Daylight UI.
2. Copy `DaylightBisCheck` into `Interface/AddOns`.
3. Enable **Valixx's BiS Check** and `/reload`.

`/bis` toggles the window. `/bis gen` generates and opens it. `/dui bis` does the same.

The filter panel beside the window uses the same settings as the Daylight UI page, including the level-range slider. Skip reputation gear leaves out pieces whose only source needs a standing you do not have. Level range keeps the generated set inside the band. Only bind on equip leaves out bind on pickup and quest items. Generate also skips a piece you cannot wear, including one that needs a profession rank you do not have. For a dual-wield spec, two one-hand weapons are kept when that pair scores above the best two-hand weapon. Opening the auction house lists bind-on-equip gear with the same filters when a piece beats what you wear. An arrow on bags, the bank, the vendor, the auction house, mail, quest items, crafted results, and loot rolls marks a piece that beats what you wear, using the selected score. Prices come from the Auction House cache kept by DaylightMogul, Daylight UI, or Auctionator. The list docks to the Mogul or Daylight UI auction window.

Item facts come from the Forever client tables, build `1.60.1.71619`. Rows the client table leaves empty are filled from the [wowsims Forever database](https://github.com/wowsims/forever) (MIT). If an item is still missing and QuestieDB is installed, BiS Check reads that item in game. Rebuild with `node Tools/build-items.js`. Source links rebuild with `node Tools/build-sources.js`.
