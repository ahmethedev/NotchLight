<p align="center">
  <img src="Resources/AppIcon-preview.png" width="128" alt="NotchLight">
</p>

<h1 align="center">NotchLight</h1>

<p align="center"><strong>Turn your Mac's notch into a fill light for video calls.</strong></p>

Joining a call from a dark room, or from the car in the evening? Instead of
opening a blank white page behind your meeting, NotchLight lights up the area
under the notch (or the edges of your screen) as an adjustable soft light.
**Only the light gets brighter.** The rest of the screen stays as dim as it
was, so you don't flood the room or the car with light. The light ignores
clicks, so your meeting app stays fully usable underneath it.

## Features

| | |
|---|---|
| **Notch mode** | A soft light hanging right below the notch, as close to the camera as it gets. |
| **Edges mode** | A ring light around the edges of the screen. Gives the most light. |
| **Both** | Notch and edges together. |
| **Brightens only the light** | The backlight is raised for the light only, and everything else is dimmed back to how it looked before. See [how it works](#how-does-only-the-light-get-brighter). |
| **Rest of screen** | Dim everything except the light even further, so less light spills around you. |
| **Extra brightness (EDR)** | Pushes the light past normal white on displays that support it. Huge on MacBook Pro XDR displays. |
| **Brightness & color temperature** | 5–100%, from 2700 K (warm) to 7500 K (daylight). |
| **Size & shape** | Notch width and height, edge thickness, softness. |
| **Turn on with camera** | Lights up when any app starts the camera and turns off when it stops. No camera permission needed. |
| **Hide from screen sharing** | The light stays out of shared screens in most apps. |
| **Works over full-screen apps** | Stays on top of Zoom, Meet and Teams in full screen. |

### Shortcuts

| Shortcut | |
|---|---|
| `⌃⌥⌘L` | Toggle the light |
| `⌃⌥⌘↑` / `⌃⌥⌘↓` | Brightness up / down |

Start NotchLight with the light already on with `open -a NotchLight --args --on`
(handy for Shortcuts or Raycast).

## How much light?

Measured on a 13" MacBook Pro (M1, no notch) in a dark room with the built-in
webcam. Auto-exposure was on, as in a real call. NotchLight ran at 100%
brightness with its other settings at their defaults. The numbers are the
face's average brightness in the camera image (0–255):

| Light | Face on camera | vs. off |
|---|---|---|
| Off | 26 | — |
| Notch | 37 | 1.4× |
| Both (notch + edges) | 93 | 3.5× |

Notch mode keeps light spill low, but on its own it isn't much light. In the
dark, use *Both* or *Edges*.

This is one room, one Mac and one run. To measure your own setup (the first run
asks for camera access for your terminal):

```bash
swiftc -O scripts/camprobe.swift -o build/camprobe
pkill -x NotchLight; build/camprobe 22 test &
sleep 7; open -a NotchLight --args --on; sleep 8; pkill -x NotchLight
```

`camprobe` prints the face's brightness twice a second and saves no images.

## What's different from Edge Light?

macOS Tahoe 26.2 added [Edge Light](https://support.apple.com/en-us/125934),
which lights up the borders of your screen during video calls. NotchLight
differs in four ways:

- **A light right under the camera.** Edge Light only lights the screen
  borders. NotchLight can also put a single light just below the notch, as
  close to the camera as it gets, and dim the rest of the screen.
- **The brightness slider changes brightness.** In Edge Light, the brightness
  slider changes the width of the effect. In NotchLight it sets how bright the
  light is (5–100%), and size is a separate setting. It can also raise the
  backlight and dim everything else back to where it was, so only the light
  gets brighter ([how](#how-does-only-the-light-get-brighter)).
- **Not tied to a call.** Edge Light lives in the Video menu that appears
  during a video call. NotchLight turns on from the menu bar, with `⌃⌥⌘L`, or
  by itself when any app starts the camera.
- **macOS 14 and later.** Edge Light needs Apple silicon and macOS 26.2.
  NotchLight runs on macOS 14 Sonoma and later.

If you're on macOS 26.2 and Edge Light is bright enough for you, you don't need
NotchLight: Edge Light is built in and moves out of your pointer's way.

### Edge Light, LightBuddy and NotchLight

| | Edge Light | [LightBuddy](https://lightbuddy.app/) | NotchLight |
|---|---|---|---|
| **Price** | Included in macOS | $4.99 once, up to 5 Macs | Free |
| **Source code** | Closed | Closed | Open (MIT) |
| **Requires** | Apple silicon, macOS 26.2+ | macOS 14+, Intel or Apple silicon | macOS 14+, built from source |
| **Where the light goes** | Screen borders | Ring around the screen | Below the notch, screen edges, or both |
| **How it turns on** | Video menu during a call; by itself in low light on Macs from 2024 on | Menu bar, any time | Menu bar or `⌃⌥⌘L`, any time; optionally when the camera starts |
| **Color** | Warm–cool slider | Temperature slider, or any color | 2700–7500 K |
| **Displays** | Built-in display (main display with an external camera) | Each display, or just one | One display you pick |
| **Near the pointer** | Moves away from it | Distorts and dims | Stays put; clicks pass through |

Checked on November 30, 2026, against
[Apple's Edge Light guide](https://support.apple.com/en-us/125934),
[lightbuddy.app](https://lightbuddy.app/), its
[Gumroad page](https://insidegui.gumroad.com/l/lightbuddy) and
[9to5Mac's LightBuddy review](https://9to5mac.com/2025/12/16/lightbuddy-is-a-new-ring-light-mac-app-with-color-control-hdr-and-multi-display-support/).
Rows we couldn't confirm for all three apps are left out.

## Install

Requires macOS 14 Sonoma or later and Xcode (or the Command Line Tools).

```bash
./scripts/build.sh --install   # build, copy to /Applications and launch
./scripts/build.sh --run       # build and launch from ./build
./scripts/build.sh             # just build → build/NotchLight.app
```

NotchLight lives in the menu bar (💡) and has no Dock icon.

## Tips

- **Most light:** turn on *Boost light*, use *Edges* or *Both*, set edge thickness to 120 pt or more and brightness to 100%.
- **Least light spill:** use *Notch* mode with *Rest of screen* at 40–60%.
- **Natural skin tones:** 4000–5000 K works well with most webcams.
- **Too harsh?** Raise softness and shorten the notch height.

## How does only the light get brighter?

The backlight lights the whole panel, so the only way to make one region
brighter is to raise the backlight and dim everything else by the same amount.
NotchLight does this in two layers:

1. **EDR (Extra brightness).** The light is drawn with values above white.
   macOS raises the backlight and compensates all other content by itself. How
   far this goes depends on the display: about 2× on MacBook Air / 13" panels,
   and much more on MacBook Pro XDR displays.
2. **Boost light.** The backlight goes to 100%, and a full-screen dimming layer
   under the light brings everything else back to its previous brightness. That
   removes the 2× limit: the lower your screen brightness, the bigger the gap
   between the light and the rest. *Rest of screen* dims the rest even further.

When the light turns off, the backlight goes back to its old level and the
dimming layer goes away.

## Technical notes

- The light is drawn by a small Metal shader into an EDR-capable layer
  (`rgba16Float`, extended linear sRGB), which is why it can exceed SDR white.
- The backlight is changed through the private `DisplayServices` framework, so
  NotchLight cannot ship on the Mac App Store. If the app crashes while the
  backlight is boosted, the old level is restored on the next launch.
- Overlay panels must be created at their real size. The window server never
  gives EDR headroom to a window created with `contentRect: .zero`.
- Camera state comes from CoreMediaIO (`kCMIODevicePropertyDeviceIsRunningSomewhere`).
- Global shortcuts use Carbon hot keys, so no Accessibility permission is needed.
- Local builds are ad-hoc signed. To distribute binaries, sign with a Developer
  ID and notarize.

```
Sources/NotchLight/
  NotchLightApp.swift      menu bar app entry point
  MenuView.swift           settings panel (SwiftUI)
  LightSettings.swift      settings, persisted in UserDefaults
  LightController.swift    windows, backlight, dimming, camera and shortcuts
  LightWindow.swift        click-through overlay panels and the dimmer
  LightView.swift          Metal/EDR light rendering
  CameraMonitor.swift      is any camera running?
  DisplayBrightness.swift  backlight control
  HotKeyCenter.swift       global shortcuts
scripts/
  build.sh                 builds the .app bundle
  make_icon.swift          generates the app icon
  camprobe.swift           measures the light on your face through the webcam
```

Inspired by the notch overlay in [Textream](https://github.com/f/textream).

## License

[MIT](LICENSE)
