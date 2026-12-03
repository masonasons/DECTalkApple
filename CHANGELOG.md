# Changelog

## Unreleased

### Added
- **Preview shortcut (⌘Return).** In the voice editor, Command-Return speaks a
  preview of the voice as currently edited. It does the same as the Test
  button and works from any control in the editor.
- **Preview in Settings (⌘Return).** Settings › Voice preview › "Preview
  current voice" speaks the selected voice with the global settings as
  currently set. Command-Return does the same from anywhere in Settings.
- **Auto-preview setting.** Settings › Voice preview › "Auto-preview when a
  voice parameter changes" (off by default). With it on, the voice editor
  speaks a preview after you change a slider or the base voice, and Settings
  speaks one after you change a global slider (rate, volume, SPF, sentence or
  comma pause). Changing the toggle, phrase or delay doesn't trigger a preview.
- **Preview delay setting.** Shown only while auto-preview is on. Sets how long
  auto-preview waits after your last change before speaking: 100–1500 ms in
  50 ms steps, default 300 ms.
- **Preview phrase setting.** The text spoken by Test, Preview current voice,
  ⌘Return and auto-preview, with a "Restore default phrase" button. Leaving it empty uses
  the default phrase.

### Changed
- Previews can now be interrupted. Moving a slider in the voice editor or a
  global slider in Settings (with auto-preview on), pressing ⌘Return, Test or
  Preview current voice, or starting a new preview cuts off the one that is
  playing, so previews never overlap.

### Fixed
- When one playback interrupted another, the interrupted audio's completion
  could reset the Playing/Stop state of the new one. Stale renders and
  completions are now ignored.
- Custom voices could be missing from Spoken Content and VoiceOver's voice
  lists until a voice was next saved in Voice Manager, because the system
  caches the synthesizer's voice list. The app now asks the system to refresh
  that list every time it launches.
