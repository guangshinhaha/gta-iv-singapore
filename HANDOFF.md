# Bay Shift 2.0 handoff

The original Singapore sandbox now launches as Bay Shift. The existing GitHub repo and Pages URLs are unchanged. The release targets Apple silicon and uses ad-hoc signing.

## Where work stopped

- The first fare starts beside the taxi. Return, F, W, then brake in the blue circle. The first destination is Marina Bay Sands.
- The latest change added optional rain with P, wet asphalt, rain noise and reduced braking grip. T changes the time. C switches driving cameras.
- Run `./test.sh` for the 806 simulation checks. The full fare test isolates the player from random traffic after entry. Tests advance the renderer delegate without attaching the live view.
- Build with `./build.sh`. To capture a scene run `"build/Bay Shift.app/Contents/MacOS/BayShift" --snap build/night.png --wait --drive --rain --tod 21`. Use --title for the title view.

## Useful next checks

1. Profile cold-start shader compilation and frame pacing on a longer drive. Three-second captures varied substantially. Check audio by ear on hardware.
2. Test rain braking, signal queues and collision recovery in live traffic. Add automated coverage for those cases. Check close camera clearance near poles.
3. Expand beyond the compact grid and improve geometry and pedestrian variety. The city is stylized and the bridge is decorative. For wider distribution, use Developer ID signing and notarization.
