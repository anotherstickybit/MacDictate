# MacDictate

Press **Option + D**, speak, then press **Option + D** again. MacDictate types into the active text field as you speak. Speech recognition runs offline on your Mac.

**[Download MacDictate.dmg](https://github.com/anotherstickybit/MacDictate/releases/latest/download/MacDictate.dmg)** · [User guide](USAGE.md) · [Release notes](https://github.com/anotherstickybit/MacDictate/releases/latest)

- Requires an Apple silicon Mac running macOS 14 or later.
- Supports dictation in English, Russian, and Ukrainian. The [interface](USAGE.md#interface-language) is available in English and Russian.
- Includes the speech model in the download (about 35 MiB).

## Quick start

1. Open the DMG, drag MacDictate to **Applications**, and launch it from there. The app is ad hoc signed and has not been notarized by Apple. If macOS blocks it, see [Installation](USAGE.md#installation).
2. In **System Settings → Privacy & Security → Accessibility**, enable MacDictate so it can type into other apps.
3. Click the waveform icon in the menu bar. Open **Dictation Language** and select **English** for English dictation.
4. Open a blank document in TextEdit. Press **Option + D** (⌥D), allow microphone access, and wait for the recording indicator.
5. Say “The weather is beautiful today.” Press **⌥D** again and keep the cursor in place until the indicator disappears.

See the [user guide](USAGE.md) to change the shortcut, recover a partial transcription, or use editors that require clipboard input.

## Privacy and clipboard

MacDictate processes audio locally in chunks of about 180 milliseconds. It does not save audio files. The time it takes words to appear varies with speech and model processing.

Direct input leaves the clipboard unchanged. In paste mode, the clipboard holds the last segment pasted. You can copy the full transcript from the menu until the next successful dictation or until you quit MacDictate.

## Build from source

On an Apple silicon Mac, install Xcode and its command line tools, Git, and stable Rust with Cargo and Rust 2024 edition support. The test also requires the Milena system voice.

```sh
git clone https://github.com/anotherstickybit/MacDictate.git
cd MacDictate
./build.sh
./test.sh
```

The build downloads pinned revisions of [TinyASR](https://github.com/dkaraush/tinyasr) and [Telegram’s model files](https://huggingface.co/TelegramMessenger/TinyASR) into `.build`. It verifies the model archives against [SHA-256 checksums](models.sha256) before extracting them. The finished image is at `dist/MacDictate.dmg`.

The test checks recognition of a synthesized Russian phrase and verifies that silence produces no text in English and Ukrainian. To test manually, dictate into TextEdit in two languages. Then switch apps during a new recording and verify that the transcript is available to paste without being typed into the other app.

## Builds and releases

The [GitHub Actions workflow](.github/workflows/build.yml) builds and verifies the DMG on pushes to `main`, pull requests, and manual runs. To try a development build, sign in to GitHub, open a successful [workflow run](https://github.com/anotherstickybit/MacDictate/actions/workflows/build.yml), and download **MacDictate-arm64** under **Artifacts**. Extract the ZIP to get the DMG.

To publish a release, update the version and build number in `Info.plist`, commit and push the changes, then push a matching version tag. For example, for version 0.4.1 run `git tag v0.4.1` and `git push origin v0.4.1`. Pushing a `v*` tag publishes a GitHub release with the DMG. Rerunning the workflow for an existing tag replaces the release asset of the same name. The workflow uses the built-in GitHub token.

For notarized distribution, sign the app with a Developer ID certificate, enable the hardened runtime with the audio input entitlement, and submit the app to Apple for notarization. Local rebuilds may require granting Accessibility access again.

## Third-party components

See [NOTICE](NOTICE), the [TinyASR license](TinyASR-LICENSE.txt), and the [Silero VAD license](Silero-LICENSE.txt).
