# Bay Shift — Singapore

An original open-world taxi game for Apple silicon Macs running macOS 12 or later. Explore a compressed, fictional Singapore built in Swift, SceneKit and SpriteKit.

[Download the Mac app](https://github.com/guangshinhaha/gta-iv-singapore/releases/latest) · [Game page](https://guangshinhaha.github.io/gta-iv-singapore/)

![Driving along Marina Bay](docs/img/drive.png)

Unzip and launch Bay Shift. The app is ad-hoc signed and has not been notarized. You can also build it locally with Xcode Command Line Tools using `./build.sh`, then `open "build/Bay Shift.app"`.

Press Return and F to enter the taxi. Drive east and stop in the blue circle at Merlion Park. Follow the minimap to the gold drop-off near Marina Bay Sands.

| Key | Action |
| --- | --- |
| W A S D | Walk or drive, with S for braking and reverse |
| F / Shift | Enter or leave a stopped car / run |
| Space / H | Handbrake / horn |
| Q E or drag / C | Orbit / toggle hood camera |
| T / P / M | Change time / toggle rain / mute |
| R / Esc | Reset / pause and show controls |

Run `./test.sh` for the simulation checks. See [HANDOFF.md](HANDOFF.md) for remaining work.
