# Jeepney Jam (Godot 4.7 Port)

A port of **Jeepney Jam** from `~/Code/crystal/garnet/engine/examples/jeepney_jam` to **Godot 4.7** (Mobile + native Metal renderer), designed for smooth 60 FPS performance on iPhone and dramatically simpler architecture by leveraging Godot's built-in engine systems.

## What Got Simpler & Faster for iPhone

| Area | Original Garnet Example | Godot 4.7 Port |
|---|---|---|
| **Rendering & iOS GPU** | Custom Metal/GLSL renderer, manual draw batching & cache budgets | Godot Mobile renderer + native **Metal** (`rendering_device/driver.ios="metal"`) |
| **Characters & Skinning** | Custom GLB parser + CPU morph-target blender (`people_*.glb`, 16 MB) + pre-warming 40 characters on CPU | Native glTF/GLB import (`crowd_m0..4.glb`, `crowd_f0..4.glb`, `driver.glb`, `husband.glb`, etc.) with GPU `Skeleton3D` skinning & `instance uniform` batching |
| **Physics & Ragdolls** | Rapier FFI + Boehm GC heap management | Native C++ **Jolt Physics** (`RigidBody3D`, `StaticBody3D`, `Area3D`) with zero GC pauses |
| **Audio** | Runtime PCM synthesis (~2,000 LOC) at startup | All 43 original SFX & 3 music tracks pre-exported to `assets/audio/` + ~160-line `Soundboard` |
| **HUD & Comic Panels** | Custom vector path cache, HarfBuzz / Core Text font bridges, custom `Viewport` compositing | Native `CanvasLayer` + `Anton`/`ArchivoBlack` fonts + native `SubViewport` for live 3D cabin cutaway panels |
| **iOS Input & Safe Area** | Custom UIKit Objective-C bridge (`host.m`, `ios_font.m`) | Built-in `Input.get_gravity()`, `InputEventScreenTouch`/`Drag`, and `DisplayServer.get_display_safe_area()` |

## Controls

| Action | Keyboard | Gamepad | iPhone (Landscape) |
|---|---|---|---|
| Steer | `A` / `D` or `←` / `→` | Left stick | Tilt phone like a wheel (or on-screen slider in Pause menu) |
| Swing rear left / right (hold) | `Q` / `E` or `J` / `L` | `LT` / `RT` or `LB` / `RB` | Swipe left / right anywhere & hold; lift to throw |
| Honk | `H` or `Tab` | `X` / `Y` | Tap |
| Pause / Back | `Esc` | Start / `B` | Top-left `II` button |
| Confirm / Skip | `Enter` / `Space` | `A` | Tap / `SKIP >>` |
| Restart | `R` | — | Pause → `RESTART` |
| Mute | `M` | — | Pause → `AUDIO` |

## Run on macOS

```sh
godot --path .
```

Or open `project.godot` in Godot 4.7 and press Play (`⌘B`).

## Export & Run on iPhone

1. Open `project.godot` in Godot 4.7.
2. Go to **Editor → Manage Export Templates…** and download the 4.7.2 templates (if not already installed).
3. Go to **Project → Export…** and select the pre-configured **iOS** preset:
   - Enter your Apple **App Store Team ID** (and optionally update `application/bundle_identifier` if needed).
   - `export_project_only` is enabled so Godot generates a ready-to-build Xcode project in `build/ios/`.
4. Open the generated `.xcodeproj` in Xcode, select your connected iPhone, and press **Run** (`⌘R`) in **Release** mode for full Metal + Jolt performance.
