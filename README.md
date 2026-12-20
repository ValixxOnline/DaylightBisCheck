# Valixx's BiS Check

Daylight UI plugin. `/bis` opens a character window with the slots around the model, like the character sheet. Generate fills it with gear for your class, level, and spec, within the level range (3 by default).

![Valixx's BiS Check](Screenshots/banner.png)

Hover a slot for the item tooltip. The tooltip shows the quest, craft, vendor, reputation, or drop, with the dungeon or zone, the NPC, and the drop chance when QuestieDB is installed.

![Character window](Screenshots/window.png)

Quest, craft, vendor, drop, and reputation links come from the [wowsims Forever database](https://github.com/wowsims/forever) (MIT). Names and drop chances are read in game from QuestieDB.

## Requirements

- Daylight UI, API 1.32
- QuestieDB for drop sources
- WoW: Forever, interface `16001`, `16002`

## Install

1. Install Daylight UI.
2. Copy `DaylightBisCheck` into `Interface/AddOns`.
3. Enable **Valixx's BiS Check** and `/reload`.

`/bis` toggles the window. `/bis gen` generates and opens it. `/dui bis` does the same.

Item facts come from the Forever client tables, build `1.60.1.71542`. Rebuild with `node Tools/build-items.js`. Source links rebuild with `node Tools/build-sources.js`.
