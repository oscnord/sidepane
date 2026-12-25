# AGENTS.md

Two macOS apps in Swift and Metal that turn a 5K iMac into a display for a MacBook over Thunderbolt.

## Layout

| Folder | What |
|---|---|
| `Sender/` | Sidepane, the MacBook app |
| `Receiver/` | Sidepane Display, the iMac app |
| `Shared/` | Compiled into both |
| `Camera/` | The camera extension and the app that installs it |
| `Microphone/` | The audio driver behind "iMac Microphone", in C |

`project.yml` generates the Xcode project and every `Info.plist`. Edit that, not the output.

## Commands

| Command | Use |
|---|---|
| `just build <scheme>` | Build `Sidepane` or `SidepaneDisplay` |
| `just run` | Build, install and open the MacBook app |
| `just deploy` | Build, install and open the iMac app over SSH |
| `just camera` | Build the camera and open its installer |
| `just microphone` | Build and install the audio driver. Someone has to type an administrator's password |

- Quit Sidepane with `osascript -e 'quit app id "io.github.oscnord.sidepane"'`, never `pkill`: macOS 27 reopens a killed menu bar app.
- Never run two copies of Sidepane.

## Checking a change

- There are no tests. Run both apps on the real pair of Macs and look at the result.
- Both apps log what they do, with fps and delay every second, under the subsystem `io.github.oscnord.sidepane`.
- With Keep a Debug Log on in an app's menu, the same lines go to `~/Library/Logs/Sidepane.log` or `~/Library/Logs/Sidepane Display.log`. Read both after a problem. The default for it is `keepsDebugLog`.
- Log through `Log`, and never log names or addresses.
- Installing or updating any app can make macOS cut the connection. The log then shows `can't send` with errno 32.
- Do not add tests unless asked.

## Rules that are easy to break

- Append to `MessageKind`, never reorder it. The raw values go over the wire.
- The iMac closes the connection on a message it doesn't know. Announce new features with an optional field in `Welcome`, and send their messages only when it is set.
- Look up private functions with `privateSymbol` and handle nil.
- Keep display sync on in `PanelRenderer`, with one picture waiting at a time. Without sync, scrolling tears. Each extra picture adds a refresh of delay.
- Never render inside `addPresentedHandler`. It crashes on a recursive lock.
- Run the iMac's camera and microphone only while an app on the MacBook uses them.
- macOS replaces the camera extension only when its build number goes up, which `just camera` handles. Reopen Sidepane afterwards.
- Load shaders with `makeLibrary(shader:)`. They compile at launch, so no Metal toolchain is needed to build.

## Code

- Swift 6, warnings are errors. The camera extension uses Swift 5 mode.
- Small files, early returns, no nested `if`.
- Comment only a reason the code can't show.
- Look in `Shared/Support/` before writing a helper.

## Git and docs

- Conventional Commits. No AI footers or co-author trailers.
- Never force push, and never amend or rebase pushed commits.
- Never commit `.env`, `Local.xcconfig`, `.superpowers/`, team IDs, host names or addresses.
- Keep plans and notes out of git.
- `README.md` is for people, this file is for agents. Describe the current state, not how it came about.
