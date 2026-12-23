# Resonant

**[Play in your browser](https://resonant.ryanhunter.io) · [Watch 22 seconds](https://raw.githubusercontent.com/artimath/resonant/main/demo/Resonant.mp4) · [Download for Apple silicon](https://github.com/artimath/resonant/releases/latest)**

Throw a marble at a bell. Then turn the bell into glass while the marble is in flight.

[![A six-marble performance in Resonant](demo/Resonant.png)](https://resonant.ryanhunter.io)

## Try the experiment

Choose **A · Fixed** and hit **Replay**. Each collision plays an identical centered strike. Switch to **B · Physical** and hit **Replay** again. Same throws, same material, same room. Now the point of impact selects a note and places it in stereo. A hard hit excites brighter modes. A glancing hit barely speaks.

The demo film starts with six seconds of each, level matched at −22 LUFS. Then you hear the same eight strikes on wood, glass, steel and bell. The timbres are stylized approximations. The app models independent point masses reflecting off a circular wall, with a musical scale mapped to its rim. Marbles pass through one another.

## Make something

On iPhone, tap **♪ Sound check**. Three notes should play. The app requests media playback on browsers that support it. Check the media volume and output route if you see three hits but hear silence. Tap it again after an interruption.

- Drag inside the wheel and release. Sweep the rim to play a run. Shift softens a single hit. Try zero gravity and 100% bounce for repeating orbits.
- Play clockwise with the home row from A through backslash. Use 1–4 for materials, X to switch models, R to replay, C to clear and Space to pause.
- **Record clip** in a supported browser saves up to 30 seconds of portrait video with instrument audio. Tap Stop to download MP4 or WebM. For a clean take, start recording and hit Replay. The canvas leaves out the controls. No microphone, camera or upload.
- **Save WAV** captures up to the last 30 seconds in stereo at 48 kHz. Replay and Clear start a new take. Native exports are 24-bit and browser exports are 16-bit.

## Build

Use [Blood 0.0.19](https://github.com/anomalyco/blood/releases/tag/v0.0.19). The Mac app targets Apple silicon, macOS 15 or later, with Swift and the macOS SDK. Tested on macOS 26.2. The release is ad hoc signed and not notarized. Build from source if macOS blocks the downloaded app.

```sh
make test       # Blood tests plus five native 12-second WAV renders
make run        # open .build/Resonant.app
make smoke      # opens a window, plays audio and exercises 10,000 pointer events
make web        # requires clang with wasm support and wasm-ld
node tests/parity.mjs
python3 -m http.server 56747 --bind 127.0.0.1 --directory .build/site
```

Open http://localhost:56747. Set BLOOD_CC and BLOOD_WASM_LD to a matching clang and wasm-ld if necessary. The web app needs HTTPS or localhost, WebAssembly and AudioWorklet. Video needs MediaRecorder and canvas capture. The optional browser check uses Playwright with Chrome installed. Run `npm install --no-save --package-lock=false playwright` then `node tests/browser.mjs` while the server runs. Run `make demo` with FFmpeg to regenerate the poster and film.

## Under the hood

Brian Jordan’s suggestion to synthesize game sounds physically prompted the experiment. The [Blood engine](src/engine.blood) runs one simulation step every 200 frames, 240 times a second. A contact excites a 16-mode [ModalVoice](https://github.com/anomalyco/blood/blob/2d107f137191b2c89b36998034017627a48fbf34/pkg/audio/dsp/synth/modal.blood), followed by stereo reflections. No samples. The [tests](src/tests.blood) check contact timing, force, panning and decay. At the defaults the five takes each produce 96 hits. The parity check compares every sample from the native build against WebAssembly.

AppKit and AVAudioEngine host the static library on Mac. In the browser a dedicated AudioWorklet runs the same Blood code and sends visual snapshots to Canvas. [Rebound](https://github.com/kkondaurov/rebound/tree/dda98ed/rebound) is another take on kinetic music with a shared clock. [Soundloom](https://github.com/OneNoted/blood-soundloom/tree/fae0916/src) takes the score-first approach. Both were references for the build and tests.

[MIT](LICENSE) · [Blood license](BLOOD-LICENSE)
