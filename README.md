# Protect the Christmas Market

You are a concrete bollard. Islamist terrorists are trying to ram vehicles into the crowd at a
European Christmas market, and you are all that stands in their way. Hold out for ten waves, until
Christmas Eve!

![The bollard stops a truck right on time, while red arrows announce the next one](docs/screenshot.png)

## Getting started

You need [Godot 4.8](https://godotengine.org/download). The standard version is enough.

```sh
git clone https://github.com/gitbaloo/protect-the-christmas-market.git
cd protect-the-christmas-market
godot --headless --import
godot
```

The third line is only needed once. It prepares the sounds and scripts, and without it the game does
not start. If you would rather use the Godot editor, open `project.godot` there and press F5. The
editor does the preparation by itself.

## Controls

|                       | Keyboard              | Gamepad             |
| --------------------- | --------------------- | ------------------- |
| Move                  | WASD or arrow keys    | Left stick or D-pad |
| Plant yourself        | Hold Space            | Hold A              |
| Start, or try again   | Enter                 | Start               |
| Pause                 | Esc or P              | Start or Back       |
| Sound on or off       | M                     |                     |
| Full screen on or off | F11                   |                     |

## How to play

- **Watch the arrows.** They show where the next vehicle comes from, and light up one after the other
  until it arrives. Be there first.
- **Plant yourself.** You cannot move while you hold Space, but a planted bollard takes hardly any
  damage.
- **Time it perfectly.** The bollard glows green for a moment after you plant it. A hit during that
  moment is a perfect block: it repairs you, and several in a row are worth more and more points.
  Every third perfect block brings a hurt visitor back.
- **Pick things up.** Mulled wine repairs you, and gingerbread hearts bring hurt visitors back.

The game is lost when 15 visitors are hurt or the bollard crumbles. After the tenth wave you have won,
and can keep going for a higher score.

| Vehicle   | From wave | Arrows       | Good to know                             |
| --------- | --------- | ------------ | ---------------------------------------- |
| Car       | 1         | Orange       | The most common one                      |
| Van       | 2         | Orange       | Hits harder than a car                   |
| Truck     | 3         | Big and red  | Drives on unless the bollard is planted  |
| Motorbike | 5         | Small yellow | The fastest of them all                  |

## Development

All graphics are drawn in code, and `tools/make_audio.py` builds every sound. It needs Python and
ffmpeg, and espeak-ng for the shouts.

The automated tests run without a window:

```sh
godot --headless --fixed-fps 60 --script tests/test_game.gd
```

The music is a medley of three traditional carols in the public domain: "O Tannenbaum", "Ihr
Kinderlein, kommet" and "Leise rieselt der Schnee".
