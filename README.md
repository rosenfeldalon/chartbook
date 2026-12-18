<img src="docs/images/icon.png" width="96" alt="Chartbook icon">

# Chartbook

A native Mac editor for printable chord charts. Enter four bars per line, add section labels, repeats and rehearsal cues, then preview the score as you type.

![Chartbook editing Chartbook Study No. 1 with a live score preview](docs/images/study-1-editor.png)

<details>
<summary>See the full A4 PDF export of Chartbook Study No. 1</summary>

<img src="docs/images/study-1-sample.png" width="595" alt="A full page of 36 bars with boxed sections, repeat marks and rehearsal cues">

</details>

## Build and install

Use a Mac with a recent Swift compiler and macOS SDK. To install Apple's Command Line Tools, run `xcode-select --install` in Terminal and finish the installer. Skip this step if you already have the tools.

From a directory where you keep projects, run the following commands.

```sh
git clone https://github.com/rosenfeldalon/chartbook.git
cd chartbook
./script/build_and_run.sh
```

The script builds the icon and app from Swift source, signs the app locally and opens it. No additional packages or developer account are required.

To keep the app in Applications, quit Chartbook, run `open outputs` and drag Chartbook.app into Applications. You can also run it directly from the outputs folder. After pulling updates, quit the app and rerun the build script. If you installed a copy in Applications, replace that copy with the new build.

## Write a chart

1. Enter the title, artist and time signature.
2. Type one bar per box. Use Tab and Shift-Tab to move between bars across rows. Arrow keys still move within the text. For two evenly spaced chords in one bar, enter `Bb F/A`.
3. Add a section name or cue above the line. Use **⌘ Return** for four more bars. The line menu lets you duplicate or reorder lines.
4. Use **⌘ S** to save editable JSON outside the build folders. Reopen it with **⌘ O**. Use **⇧ ⌘ E** for PDF or **⌘ P** to print.

The layout fits nine lines per A4 page. Staff rests are placeholders for chord changes. Individual melody notes and precise rhythmic placement are outside the editor's scope.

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

Each quoted row holds four bars separated by pipes. Use spaces for multiple chords and leave a bar empty for a rest. Use `""` for an unknown artist. New charts start in 4/4. Open the JSON in Chartbook to add cues, sections and repeats or change the meter. The PDF command accepts saved app charts and uses the same renderer as the preview. Both commands refuse to overwrite an existing output. Choose another filename when exporting a revision.

Run `./outputs/chartbook --help` for syntax or `./script/test_cli.sh` after building to check creation, export and error handling. The checks intentionally trigger three errors before printing a success message.

## Feature wishlist

These ideas are open for discussion. [Request a feature](https://github.com/rosenfeldalon/chartbook/issues/new) or share a rehearsal problem you’d like Chartbook to solve.

- **Transpose a chart** by key or semitone, including slash bass notes and a choice of sharps or flats.
- **Plan page turns** by keeping sections together or starting a new page at a rehearsal mark.
- **Place chords on specific beats** so a change on beat four lands where players expect it.
- **Add first and second endings** for repeated sections that resolve differently.
- **Build a set list** and export the songs in performance order as one PDF.

## Contributing

Pull requests are welcome. Fork the repository, create a branch from `main` and keep each change focused. For a larger feature, open an issue first so we can discuss the workflow.

Run `./script/build_and_run.sh test` followed by `./script/test_cli.sh`. In your pull request, describe what changed and what you tested. For editor or print layout changes, include a screenshot or sample export using original demo material. Keep personal charts and build products out of the commit.

## License

Chartbook is available under the [MIT License](LICENSE).
