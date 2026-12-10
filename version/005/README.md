# jeng - An evolving game + engine hybrid project

jeng is an iterative game+engine hybrid project written in jai.
The core idea is to build a prototype and lean game engine with minimal dependencies and files.

Each iteration focuses on creating a new prototype.
Fully copying the engine source code is intended, making it easier to iterate quickly for the current prototype.


# Game - RECURSE
![Game](screenshot.gif)

## Compile and Run Game
```run.bat```

### Compile and Boot into Different Plugins
Boot into asset manager:

```run.bat assets```

Boot into level editor:

```run.bat editor```

# Game/Engine Features
- plugin support
- level editor
  - save/load asset serializer
- asset manager
  - textures
  - sprites
  - sfx / music
- command line terminal
- rendering
  - nested rendering
  - color pallet swapping
- gameplay
  - nested worlds
  - world as a pickup
  - 15 puzzle levels to explore


## How to Play
Science your way out.

| Action | Key |
|----------|----------|
| Move   | WASD/Arrows   |
| Enter Warp   | Q   |
| Pickup   | E   |
| Mute   | F2   |
| Edit/Play   | F5   |
| Exit   | ESC   |
| Terminal   | `   |

## Terminal Commands
Open terminal.

```help```

