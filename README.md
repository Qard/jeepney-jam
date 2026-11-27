# Jeepney Jam

Your jeepney's accelerator is stuck flat out and there are no brakes! Swing the open back through pickup rings to scoop up passengers, dodge (or smash through) oncoming traffic, and fling riders through their matching doorways to reach ₱500 as fast as you can.

**[Play in Browser](https://qard.github.io/jeepney-jam/play.html)** · **[Website](https://qard.github.io/jeepney-jam/)** · **[Support](https://qard.github.io/jeepney-jam/support.html)** · **[Privacy Policy](https://qard.github.io/jeepney-jam/privacy.html)**

## Features

- **3 Routes:** Town, Island, and City — from narrow market streets and coastal sunset cliffs to wide two-way neon avenues with 2× fares.
- **5 Times of Day:** Dawn, Day, Sunset, Dusk, and Night.
- **Comic-Book Presentation:** Cel-shaded 3D visuals with live 3D cabin cutaway comic panels for boarding and fare collection.
- **Play Anywhere:** Built for iPhone, iPad, desktop, and web with tilt, touch slider, keyboard, and gamepad support.

## Controls

| Action | Keyboard | Gamepad | iPhone / iPad (Landscape) |
|---|---|---|---|
| Steer | `A` / `D` or `←` / `→` | Left stick | Tilt device (or on-screen slider in Pause menu) |
| Swing rear left / right (hold) | `Q` / `E` or `J` / `L` | `LT` / `RT` or `LB` / `RB` | Swipe left / right & hold; release to throw |
| Honk | `H` or `Tab` | `X` / `Y` | Tap |
| Pause / Back | `Esc` | Start / `B` | Top-left `II` button |
| Confirm / Skip | `Enter` / `Space` | `A` | Tap / `SKIP >>` |
| Restart | `R` | — | Pause → `RESTART` |
| Mute | `M` | — | Pause → `AUDIO` |

## Running Locally

Built with [Godot 4.7](https://godotengine.org/).

```sh
godot --path .
```

Or open `project.godot` in Godot 4.7 and press Play (`⌘B` / `F5`).

## Exporting

1. Open `project.godot` in Godot 4.7.
2. Install the matching export templates via **Editor → Manage Export Templates…**.
3. Open **Project → Export…** and choose the **iOS**, **macOS**, or **Web** preset:
   - **iOS:** Generates an Xcode project in `build/ios/` ready to sign and run on iPhone or iPad.
   - **Web:** Automatically built and deployed to GitHub Pages on every push to `main` via [`.github/workflows/deploy-pages.yml`](.github/workflows/deploy-pages.yml).
