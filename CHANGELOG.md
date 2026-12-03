# Changelog

## Unreleased

### Added
- **Preview shortcut (⌘Return).** In the voice editor, Command-Return speaks a
  preview of the voice as currently edited. It does the same as the Test
  button and works from any control in the editor.
- **Auto-preview setting.** Settings › Voice preview › "Auto-preview when a
  voice parameter changes" (off by default). With it on, the voice editor
  speaks a preview after you change a slider or the base voice.
- **Preview delay setting.** Shown only while auto-preview is on. Sets how long
  auto-preview waits after your last change before speaking: 100–1500 ms in
  50 ms steps, default 300 ms.
- **Preview phrase setting.** The text spoken by Test, ⌘Return and
  auto-preview, with a "Restore default phrase" button. Leaving it empty uses
  the default phrase.

### Changed
- Previews can now be interrupted. Moving a slider (with auto-preview on), pressing
  ⌘Return or Test, or starting a new preview cuts off the one that is playing,
  so previews never overlap.

### Fixed
- When one playback interrupted another, the interrupted audio's completion
  could reset the Playing/Stop state of the new one. Stale renders and
  completions are now ignored.
