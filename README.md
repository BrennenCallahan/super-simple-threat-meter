# Super Simple Threat Meter (Highest Threat Line)

A small box that lists who has threat on your current target, highest first.
Built for WoW: Forever (interface 16001).

## Install

1. Copy the `HighestThreatLine` folder into `World of Warcraft\_forever_\Interface\AddOns\`
2. The result should be `...\AddOns\HighestThreatLine\HighestThreatLine.toc`
3. Close the game completely and start it again.

## Using it

- Drag the title bar (top border) to move the box.
- Drag the grip in the bottom-right corner to resize it. It shows 5 rows by default;
  making it taller reveals more, up to 15.
- It only lists anything while you have a living, attackable target.

## Commands

| Command | What it does |
| --- | --- |
| `/htl` | Shows or hides the box |
| `/htl reset` | Puts the box back at its default position and size |

Position, size and the shown/hidden state are saved between sessions.
