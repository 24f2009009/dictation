<p align="center"><img src="docs/icon.png" width="128" alt="FreeFlow icon"></p>

# FreeFlow

Private, on-device dictation for Mac. Press a shortcut, speak, and the text appears at your cursor in any app.

## Features
- **Hold to talk** (Right Option) or **press to start and stop** (Option+Space), both changeable
- Speech recognition with Parakeet TDT 0.6B v2 (**English only**)
- Optional text cleanup with Qwen3 0.6B
- Latest recording playback and transcript
- Menu bar app with start and stop sounds

## Requirements
- A Mac with Apple silicon (M1 or later)
- macOS 14 or later (tested on macOS 27 with an M1 and 8 GB RAM)
- An internet connection to download the models once

## Install
1. Download the `.dmg` from the [latest release](../../releases/latest).
2. Open it and drag **FreeFlow** into **Applications**.
3. Open FreeFlow. macOS will block it because the app is not notarized by Apple.
4. Go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway**. Only do this if you trust this project.

## First run
1. Allow **Accessibility** access (needed for shortcuts and typing), then quit and reopen FreeFlow.
2. On the **Models** page, click **Download Model**. To use cleanup, turn on **Clean up text** and download that model too.
3. Click into any text field, hold Right Option and speak. Allow the microphone when asked, then try again.

## Privacy
Transcription and cleanup run on your Mac. Audio and text are not uploaded. Only your latest recording is kept, in a temporary folder. Text is inserted through the clipboard, which is then restored, so clipboard managers may record it.

## Known limitations
- Cleanup can reword or drop words. Turn it off when exact wording matters.
- Some apps and password fields may not accept inserted text.
- After updating, you may need to remove FreeFlow from Accessibility and add it again.

## Build from source
1. Install Xcode and its Metal Toolchain (**Settings → Components**).
2. Open `Dictation.xcodeproj`, choose your team, and press **⌘R**.

To build a `.dmg`: `./make_dmg.sh 1.0.0`

## Credits
- [FluidAudio](https://github.com/FluidInference/FluidAudio) (Apache 2.0)
- [MLX Swift LM](https://github.com/ml-explore/mlx-swift-lm) (MIT)
- [swift-transformers](https://github.com/huggingface/swift-transformers) and [swift-huggingface](https://github.com/huggingface/swift-huggingface) (Apache 2.0)
- Parakeet TDT 0.6B v2 by NVIDIA (CC BY 4.0)
- Qwen3 0.6B by the Qwen team (Apache 2.0)

## License
See [LICENSE](LICENSE).
