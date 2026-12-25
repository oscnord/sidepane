# Sidepane

I had a 2019 5K iMac that I hardly used, standing next to my MacBook Pro, and I wanted it to be a monitor. With one app on each Mac and a Thunderbolt cable between them, the iMac becomes a 5K display running at 60 fps.

The iMac's speakers, camera and microphone work from the MacBook too, and the brightness keys control its screen.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="Images/menu-dark.png">
    <img src="Images/menu-light.png" width="676" alt="Sidepane's menu on the MacBook while the iMac is connected, and the same menu with its settings unfolded">
  </picture>
</p>

## How it works

The M3 Pro's HEVC encoder only reached about 50 fps at this size, so Sidepane doesn't send video. The MacBook's GPU packs the parts of the screen that changed into BC7, a texture format that the iMac's GPU can draw as it is. That is a lot more data than video would be, but the cable can carry it.

A change on the MacBook takes 20 to 40 ms to show up on the iMac, measured from screen capture to the iMac's screen with an M3 Pro and a Radeon Pro 570X.

Creating the extra display takes private macOS functions, so a macOS update can break Sidepane.

## Build

The MacBook needs macOS 14.2 and Xcode 26, the iMac macOS 14. Newer versions are fine. Thunderbolt Bridge has to be on in the network settings of both, which it normally is.

```sh
brew install xcodegen just
just run                     # builds Sidepane, installs it and opens it
just build SidepaneDisplay   # builds the iMac app
```

Copy `build/Build/Products/Release/Sidepane Display.app` to the iMac's Applications folder and open it. If you turn on Remote Login on the iMac and put its address in `.env`, `just deploy` does the building and copying for you.

```sh
DISPLAY_HOST=alex@imac.local
```

Without a certificate, macOS may ask for the same permissions again after every build. To sign with your own, create `Local.xcconfig`:

```
CODE_SIGN_IDENTITY = Apple Development
DEVELOPMENT_TEAM = ABCDE12345
```

## Use

Plug in the cable, open both apps and turn on the iMac in Sidepane's menu on the MacBook. The first time, macOS asks you to allow Screen & System Audio Recording. After that the two find each other on their own. Press Esc on the iMac to disconnect.

It also works with the MacBook's lid closed, if you have a keyboard and mouse connected to it. Plug in the iMac and the MacBook wakes up by itself.

The iMac remembers the first MacBook that connects and turns away any other. Choose Forget in its menu if you want to switch. What goes over the cable isn't encrypted.

### Camera

The camera is a separate app because macOS only accepts camera extensions signed with a paid Apple developer account. With your team in `Local.xcconfig`, run:

```sh
just camera
```

Then turn on Sidepane Camera in System Settings, under General > Login Items & Extensions > Camera Extensions, and reopen Sidepane. Pick iMac Camera in your video app, and allow the camera on the iMac when it asks.

### Microphone

The microphone needs a small audio driver on the MacBook. This builds and installs it, and asks for your password:

```sh
just microphone
```

Sound stops for a few seconds while it does. The iMac asks once if Sidepane Display may use its microphone. Allow that before you connect, because the picture covers the question.

Then pick iMac Microphone in your call or recording app. The iMac only listens while an app on the MacBook is using it.

## Licence

[MIT](LICENSE)
