# Car Mod Garage

A garage tech demo for deep car customisation, made in Godot 4, with one original car built entirely from code:
the **Kaizen RS**, a 90s twin-turbo coupe.

## Download
**Actions** tab → newest run → **CarModGarage-Windows** at the bottom → unzip → run `CarModGarage.exe`.
Windows may warn about an unknown app: click **More info → Run anyway**.

## Add your own car models
Put a `.glb` or `.gltf` car into a folder called `cars` **next to `CarModGarage.exe`** and start the game; it shows up
with the `<` `>` arrows at the top of the menu. (Or add it to the `models` folder in this repo to build it into the game.)

The game scales and centres the car automatically, then:
- **Paint**: uses the material named like *body / paint / carpaint* (or the largest surface) for colour and finish
- **Wheels**: if the four wheels are separate parts named like *wheel / tire / rim*, it swaps in moddable wheels
  (rims, size, width, offset, tyres, camber, brakes)
- **Glass**: materials named *glass / window* get the window-tint setting
- **Stance, underglow** work on any model
- If the car faces backwards, use **Model → Turn the car around**

## Controls
- Left/right drag: orbit · Wheel: zoom · Middle drag: pan
- F11: fullscreen · F12: screenshot (saved to your Pictures folder)
- **Graphics** button (bottom of the menu): Low / Medium / High / Ultra. Use Low if it runs slow.
- Builds save automatically.

## Mods
Paint (colour, 7 finishes, two-tone), liveries, 10 rim styles, rim size/width/offset, tyre profile, stretch, white letters,
ride height and camber front/rear, brakes, front bumpers, rear diffusers, spoilers, fender flares, widebody, side skirts,
mirrors, hoods, roofs, exhausts and tips, headlight tint, underglow, window tint, seats, steering wheel, roll cage, number plate.
