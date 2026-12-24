# Sidepane

Sidepane turns a 5K iMac into an external display for a MacBook, over a Thunderbolt cable. It shows 5120×2880 pixels (2560×1440 points) at 60 fps.

- The iMac connects by itself after the first time, and sleeps and wakes with the MacBook.
- The brightness slider and keys control the iMac's backlight.
- Sound can play on the iMac, with the MacBook's volume and mute keys.
- Video apps on the MacBook can use the iMac's camera.
- The iMac can be the main display, with the menu bar and Dock.
- System Settings offers the iMac's own sizes, from 1600×900 to 3200×1800.
- The picture stays visible when the iMac is locked.

## Requirements

- A MacBook with macOS 14.2 or later
- A 5K iMac with macOS 14 or later
- A Thunderbolt cable
- The Thunderbolt Bridge network service on both Macs, which is on by default

Sidepane uses private macOS functions, for example to create the extra display. A macOS update can break it.

## Install

There are two apps: Sidepane for the MacBook and Sidepane Display for the iMac. Build both on the MacBook with Xcode 26 or later.

```sh
brew install xcodegen just
just run                     # builds Sidepane, installs it and opens it
just build SidepaneDisplay   # builds the iMac app
```

Copy `build/Build/Products/Release/Sidepane Display.app` to the iMac's Applications folder and open it.

With Remote Login on, `just deploy` builds the iMac app and copies it over SSH. Put the iMac's address in a file named `.env`:

```sh
DISPLAY_HOST=alex@imac.local
```

Builds are signed ad hoc, so macOS can ask for permissions again after each one. To sign with your own identity, create `Local.xcconfig`:

```
CODE_SIGN_IDENTITY = Apple Development
DEVELOPMENT_TEAM = ABCDE12345
```

### Camera

The camera is a separate app for the MacBook, because macOS only accepts a camera extension signed with a paid Apple developer account. With your team in `Local.xcconfig`, run:

```sh
just camera
```

1. Turn on Sidepane Camera in System Settings, under General, Login Items & Extensions, Camera Extensions.
2. Quit and reopen Sidepane.
3. Allow the camera when Sidepane Display asks on the iMac.
4. Choose iMac Camera in a video app.

## Use

1. Connect the cable and open Sidepane Display on the iMac.
2. Click Connect in Sidepane's menu on the MacBook.
3. Allow Screen & System Audio Recording when macOS asks.

The brightness keys control the iMac while the pointer is on it. Choose Allow Brightness Keys… in the menu, then reconnect.

Press Esc on the iMac to disconnect. When it is locked, use the MacBook's menu.

The iMac accepts connections only over Thunderbolt, and only from the first MacBook that connected. Choose Forget in its menu to use another one. The connection is not encrypted.

## Performance

The MacBook's GPU compresses the area that changed to BC7, a texture format the iMac's GPU draws directly. The iMac draws the pointer itself.

| Part of the screen that changes | Delay from capture to shown on the iMac |
|---|---|
| All of it | 24 to 40 ms |
| A tenth | 20 to 37 ms |

Each picture waits for the iMac's next refresh, so that scrolling doesn't tear. The delay varies because the two Macs don't refresh at the same moment.

Measured at 60 fps with a 14-inch M3 Pro MacBook Pro and a 2019 iMac with a Radeon Pro 570X.

Apps that put a filter over the whole display, such as software dimming in BetterDisplay, add about 10 ms.

## Licence

[MIT](LICENSE)
