# Changelog

## Unreleased

### Added

- Create a [stage copy](docs/stage.md) with measure anchors, weighted chord changes, rehearsal boxes, a lower form list, repeat barlines and alternate endings. The app and CLI share measured A4 pagination.
- Reject unknown chart fields on open to prevent silent data loss.

- Move between bars across row boundaries with Tab and Shift-Tab.
- Transpose into an editable copy from the Mac toolbar or CLI. Choose flats or sharps and shift slash bass notes along with chord roots.
- Enter `%`, `%2` or `%4` for one-, two- or four-bar repeats. Valid repeat signs survive transposition. Invalid groups stay visible as text.
- Open the [editable study](examples/study-1.json) and follow the [JSON format guide](README.md#json-format-for-exporters).

### Improved

- Chord roots and slash bass notes use smaller, raised accidentals. Section repeats have clearer dots and barlines.
- Section labels sit beside their cues above the corresponding chords.
- Each page starts with the meter. Later pages reserve space for the page number and keep continuous bar numbering.

## [0.1.0](https://github.com/rosenfeldalon/chartbook/tree/v0.1.0) — 2026-12-18

- First source release with a native Mac editor, editable JSON charts, live preview, A4 PDF export and printing.
- Command-line tools for creating charts and rendering PDFs.
