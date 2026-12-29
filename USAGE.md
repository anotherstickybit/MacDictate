# Using MacDictate

[Project overview](README.md) · [Download MacDictate.dmg](https://github.com/anotherstickybit/MacDictate/releases/latest/download/MacDictate.dmg)

## Installation

1. On an Apple silicon Mac running macOS 14 or later, open the downloaded DMG. Drag MacDictate to **Applications** and launch it from there.
2. If macOS cannot verify the developer, check that you downloaded the app from this project's GitHub release. Only if you trust the download, open **System Settings → Privacy & Security**, find the MacDictate warning, and choose **Open Anyway** if available.
3. Enable MacDictate in **System Settings → Privacy & Security → Accessibility**. This lets it enter text in other apps.

MacDictate runs in the menu bar. Look for the waveform icon at the top of the screen.

## Interface language

MacDictate follows your macOS language preferences. To use English or Russian just for MacDictate, open **System Settings → General → Language & Region → Applications**. Click **+**, choose MacDictate and the language, then click **Add**. If MacDictate is already listed, change the language in its row. Quit and reopen the app to apply the change.

The interface language and dictation language are independent. Changing one leaves the other unchanged.

## Dictate into a text field

1. Click the waveform icon and open **Dictation Language** to choose the language. The choices are Russian, English, and Ukrainian, in that order.
2. Click where you want the text to appear. Press **Option + D** (⌥D) or choose **Start Dictation**.
3. Allow microphone access the first time you dictate. Wait for the recording indicator before speaking.
4. Watch the text appear. The last few words may change as you continue speaking. Avoid typing, moving the cursor, or switching windows during dictation.
5. Press **⌥D** again or choose **Stop and Insert**. Wait for the indicator to disappear before editing.

## Direct input and paste mode

Direct input updates the text as you speak and preserves your clipboard.

If an editor does not support direct input, MacDictate automatically pastes confirmed phrases with **⌘V** during pauses and when you stop. To force this mode, enable **Paste Phrases with ⌘V** before recording. MacDictate monitors clicks and keystrokes in this mode so it can stop pasting when you start editing. The clipboard retains the last segment pasted.

### Recover missing text

If insertion fails, MacDictate copies the full transcript to the clipboard. You can also copy the last transcript by choosing **Copy Last Transcript** after a successful dictation. Select any part of the dictation already inserted, then press **⌘V** to replace it with the full text. The last transcript stays in memory until the next successful dictation or until you quit.

## Settings

- **Keyboard shortcut** — Choose **Change Keyboard Shortcut…**. Press a letter, digit, Space, or F1–F12 with Control, Option, or Command. You can add Shift. Save the new shortcut or use the button marked ⌥D to restore the default. MacDictate reserves ⌘V for pasting. If macOS rejects a new shortcut, the previous one stays active.
- **Launch at login** — Toggle **Launch at Login** and approve it in System Settings if prompted. Launching the app does not start recording.

## Troubleshooting

| Problem | What to try |
| --- | --- |
| ⌥D does nothing | Start dictation with **Start Dictation**. If another app uses the shortcut, choose a different one in [Settings](#settings). |
| Microphone access was denied | Enable MacDictate in **System Settings → Privacy & Security → Microphone**. |
| The app asks for Accessibility access again after an update | In **Accessibility**, remove the old entry with −, add MacDictate from Applications with +, then relaunch it. |
| Text appears in TextEdit but not in another editor | Enable paste mode and pause after the first phrase. |
| Only part of the text appeared | Follow [Recover missing text](#recover-missing-text) before starting another recording. |
