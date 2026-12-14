<p align="center">
  <a href="https://guangshinhaha.github.io/gta-iv-singapore/"><img src="docs/img/readme/bay-shift.jpg" width="100%" alt="Bay Shift — Singapore. Night falls. Your shift begins."></a>
</p>

<div align="center">

**An open-world taxi game set in a fictional Singapore. Built for Mac.**

<a href="https://github.com/guangshinhaha/gta-iv-singapore/releases/download/v2.0.0/Bay-Shift-macOS.zip"><img src="docs/img/readme/download.svg" height="52" alt="Download Bay Shift 2.0 for Mac (ZIP)"></a>&nbsp;&nbsp;<a href="https://guangshinhaha.github.io/gta-iv-singapore/"><img src="docs/img/readme/site.svg" height="52" alt="Visit game site"></a>

<sub>Apple silicon &nbsp; • &nbsp; macOS 12+ &nbsp; • &nbsp; <a href="https://github.com/guangshinhaha/gta-iv-singapore/releases/tag/v2.0.0">Release notes</a></sub>

</div>

## One city. One yellow cab.

Your first passenger is waiting at Merlion Park. Cross the waterfront before time runs out, watch for ERP tolls and leave room to brake when the rain hits. Once you drop them at Marina Bay Sands, the next fare is yours to take.

<p align="center">
  <a href="docs/img/readme/curbside.jpg"><img src="docs/img/readme/curbside.jpg" width="49%" alt="On foot beside a yellow taxi on the Marina Bay promenade"></a>
  <a href="docs/img/readme/after-dark.jpg"><img src="docs/img/readme/after-dark.jpg" width="49%" alt="Driving through rain under the streetlights on Bayfront Avenue"></a>
</p>

**Take the long way home.** Step out to explore the Supertrees, follow the elevated MRT past the shophouses or switch to the hood camera for a night drive. Push your luck in traffic and you might pick up a police tail.

## Start your shift

1. Unzip the [Mac download](https://github.com/guangshinhaha/gta-iv-singapore/releases/download/v2.0.0/Bay-Shift-macOS.zip) and open **Bay Shift**. The app is ad-hoc signed and hasn’t been notarized by Apple.
2. Press <kbd>Return</kbd> to start, then <kbd>F</kbd> to get into the yellow cab.
3. Hold <kbd>W</kbd> to pull away. Brake with <kbd>S</kbd> inside the **blue pickup ring**, then follow the minimap to the **gold drop-off**.

<details>
<summary><strong>Keyboard controls</strong></summary>

| On the road | Keys |
| --- | --- |
| Walk or drive | <kbd>W</kbd> <kbd>A</kbd> <kbd>S</kbd> <kbd>D</kbd> · S brakes, then reverses |
| Enter or exit a stopped car | <kbd>F</kbd> |
| Run on foot | <kbd>Shift</kbd> |
| Handbrake · Horn | <kbd>Space</kbd> · <kbd>H</kbd> |
| Orbit camera | <kbd>Q</kbd> <kbd>E</kbd> or drag the mouse |
| Switch hood and chase cameras | <kbd>C</kbd> |
| Advance time · Toggle rain | <kbd>T</kbd> · <kbd>P</kbd> |
| Mute · Reset · Pause | <kbd>M</kbd> · <kbd>R</kbd> · <kbd>Esc</kbd> |

</details>

<details>
<summary><strong>Build and test on macOS</strong></summary>

Bay Shift generates the city, vehicles and characters in Swift using SceneKit and SpriteKit. Install Xcode Command Line Tools, then run these commands on an Apple silicon Mac.

```sh
git clone https://github.com/guangshinhaha/gta-iv-singapore.git
cd gta-iv-singapore
./build.sh
open "build/Bay Shift.app"
```

Run `./test.sh` for the simulation checks. The [developer handoff](HANDOFF.md) covers the test route, profiling notes and remaining work.

</details>
