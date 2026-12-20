<img src="docs/images/icon.png" width="96" alt="Chartbook icon">

# Chartbook

A native Mac editor for printable chord charts. Enter four bars per line, add section labels, repeats and rehearsal cues, then preview the score as you type.

![Chartbook editing Chartbook Study No. 1 with a live score preview](docs/images/study-1-editor.png)

<details>
<summary>See the full A4 PDF export of Chartbook Study No. 1</summary>

<img src="docs/images/study-1-sample.png" width="595" alt="A full page of 36 bars with boxed sections, repeat marks and rehearsal cues">

</details>

[See what changed](CHANGELOG.md)

## Build and install

The editor uses SwiftUI’s `onKeyPress` for bar navigation, which requires macOS 14 or later at the source level. Testing covered macOS 27.0.1 on Apple silicon. Validation on macOS 14 and identification of the oldest working configuration remain open. Physical printing has not been verified.

Use a Mac with a recent Swift compiler and macOS SDK. To install Apple's Command Line Tools, run `xcode-select --install` in Terminal and finish the installer. Skip this step if you already have the tools.

From a directory where you keep projects, run the following commands.

```sh
git clone https://github.com/rosenfeldalon/chartbook.git
cd chartbook
./script/build_and_run.sh
```

The script builds the icon and app from Swift source, signs the app locally and opens it. No additional packages or developer account are required.

To keep the app in Applications, quit Chartbook, run `open outputs` and drag Chartbook.app into Applications. You can also run it directly from the outputs folder. After pulling updates, quit the app and rerun the build script. If you installed a copy in Applications, replace that copy with the new build.

## Try the editable study

After the clone and build steps above, run these commands from the repository root in one Terminal session. Each run creates a fresh directory in your home folder for a working copy of [Chartbook Study No. 1](examples/study-1.json).

```sh
study=$(mktemp -d "$HOME/Chartbook-study.XXXXXX") &&
  cp examples/study-1.json "$study/Study.json" &&
  open -a "$PWD/outputs/Chartbook.app" "$study/Study.json"
```

Change the first chord or the “Drums in” cue at bar 9. Check the live preview and press **⌘ S**. In the same Terminal session, render the saved copy and open the PDF.

```sh
./outputs/chartbook pdf "$study/Study.json" "$study/Study.pdf" &&
  open "$study/Study.pdf"
```

Choose another PDF filename for each revision. To render the untouched original, use `examples/study-1.json` as input. The CLI refuses to overwrite an existing output.

## Write a chart

1. Enter the title, artist and time signature.
2. Type one bar per box. Use Tab and Shift-Tab to move between bars across rows. Arrow keys still move within the text. For two evenly spaced chords in one bar, enter `Bb F/A`.
3. Add a section name or cue above the line. Use **⌘ Return** for four more bars. The line menu lets you duplicate or reorder lines.
4. Use **⌘ S** to save editable JSON outside the build folders. Reopen it with **⌘ O**. Use **⇧ ⌘ E** for PDF or **⌘ P** to print.

The original layout fits nine lines per A4 page. Staff rests are placeholders for chord changes. Individual melody notes and precise rhythmic placement are outside the editor's scope.

## Stage charts

To add rehearsal boxes inside a row, a vertical form list below the score or first and second endings, make a [versioned stage copy](docs/stage.md). Use JSON to define the arrangement. Open the copy in the editor to work on chords and row cues, preview, transpose, export or print. Stage charts reflow dense systems on A4 and keep the form with the last music.

<img src="docs/images/stage-proof.png" width="595" alt="Seven written bars with a repeat beginning at bar two, two alternate endings and four visits below the music">

## Transpose a copy

Choose **Transpose** in the toolbar, select a shift from −11 to +11 semitones and choose flats or sharps. **Create Copy** opens a new untitled chart. Save it under a new name. A shift of zero respells notes. Review any flagged symbols before playing.

From Terminal, with a saved chart and an unused output filename, run

```sh
./outputs/chartbook transpose song.json higher.json 2 flats
```

The app and CLI shift uppercase A–G roots and slash bass notes together. For example, moving `Bbmaj7/D Eb F/A` up two semitones gives `Cmaj7/E F G/B`. Common suffixes, cues, whitespace and repeat marks are preserved. Unrecognized tokens stay unchanged. The CLI reports them on standard error.

## Repeat bars

Type a repeat token by itself in a bar. The live score and PDF draw a musical repeat sign in place of the rest. The editable JSON keeps your exact text. Transposition preserves repeat signs and shifts the chords they refer to.

| Entry | Result |
| --- | --- |
| `%` | Repeat the previous bar, including all its chords. |
| `%2` | Repeat the previous two bars. Leave the next box empty. |
| `%4` | Repeat the preceding four bars. Enter it in the first box and leave the other three empty. |

For example, `C G|Am|%2|` plays the first two bars twice. A group must fit on one row and have enough preceding bars. Invalid entries display as literal text so existing chords stay visible. Use the repeat checkboxes for section boundaries.

## Test the build

```sh
./script/build_and_run.sh test
```

This builds the app, writes an original example to `outputs/Sample.pdf` and checks JSON round-tripping, pagination and PDF title text. Generated files stay in `work/` and `outputs/`.

## Command line

Build only the command-line tool on macOS with `./script/build_and_run.sh cli`. The normal app build also includes the tool. Run these commands from the repository root.

```sh
./outputs/chartbook new song.json "Practice Loop" "Chartbook Demo" \
  'Bb F/A|Gm|Eb|F' 'Cm7|F7|Bb|Bb'
./outputs/chartbook pdf song.json song.pdf
```

Each quoted row holds four bars separated by pipes. Use spaces for multiple chords and leave a bar empty for a rest. Use `""` for an unknown artist. New charts start in 4/4. Open the JSON in Chartbook to add cues, sections and repeats or change the meter. The PDF command accepts saved app charts and uses the same renderer as the preview. All commands refuse to overwrite an existing output. Choose another filename when exporting a revision.

Run `./outputs/chartbook --help` for syntax or `./script/test_cli.sh` after building to check creation, export and error handling. The checks intentionally exercise error paths, including existing files and unsupported formats.

## JSON format for exporters

Use a UTF-8 JSON object. All fields below are required, including empty strings and false flags. See the [complete example](examples/study-1.json).

| Object | Keys | Type and meaning |
| --- | --- | --- |
| Chart | `title`, `artist`, `meter` | Strings. Use a meter such as `"4/4"`. It labels the first staff on every page. |
| Chart | `lines` | Nonempty array of row objects in playing order. |
| Row | `id` | UUID string unique within this chart. Preserve it when editing the row. |
| Row | `bars` | Array of exactly four strings. Use `""` for a rest. |
| Row | `section`, `cue` | Strings for the boxed label and rehearsal text above this row. |
| Row | `start`, `end` | JSON booleans for repeat marks at the start and end of this row. |

Reserve the whole-bar strings `"%"`, `"%2"` and `"%4"` for [repeat notation](#repeat-bars). They refer to the preceding one, two or four bars. Include the remaining empty strings in a group, keep the group on one row and retain four entries per row. Older renderers such as v0.1.0 show these tokens as literal chord text and the empty slots as rests. For those readers, expand repeats into the actual chord strings before export.

Whitespace separates chord symbols within a bar. The renderer gives each symbol an equal share of the width. For example, `"Eb F"` places the changes at the start and midpoint. There are no beat offsets or durations. Keep precise timing in the source system and flag any approximation. A final partial row needs explicit rest padding, which adds printed bars.

The format above remains the unversioned default for new charts. The [stage format](docs/stage.md) wraps it in a separate document. Both readers reject unknown fields to prevent data loss on save.

## Feature wishlist

These ideas are open for discussion. [Request a feature](https://github.com/rosenfeldalon/chartbook/issues/new) or share a rehearsal problem you’d like Chartbook to solve.

- **Plan page turns** by keeping sections together or starting a new page at a rehearsal mark.
- **Place chords on specific beats** so a change on beat four lands where players expect it.
- **Edit endings visually** by selecting bars in the score.
- **Build a set list** and export the songs in performance order as one PDF.

## Contributing

Pull requests are welcome. Fork the repository, create a branch from `main` and keep each change focused. For a larger feature, open an issue first so we can discuss the workflow.

Run `./script/build_and_run.sh test` followed by `./script/test_cli.sh`. In your pull request, describe what changed and what you tested. For editor or print layout changes, include a screenshot or sample export using original demo material. Keep personal charts and build products out of the commit.

## License

Chartbook is available under the [MIT License](LICENSE).
