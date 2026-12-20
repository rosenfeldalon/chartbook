# Stage charts

Create a new file for the stage arrangement. Keep the source chart for older readers.

```sh
./outputs/chartbook stage-copy song.json stage.json
./outputs/chartbook pdf stage.json stage.pdf
```

The CLI preserves the original and refuses to replace an output. It moves each row section to a landmark on the first bar and adds one visit in written order. It leaves cues intact. If a row has repeat flags, review and clear those flags in a separate working copy first. Recreate the confirmed ranges explicitly. Keep different or uncertain variants written out.

Run `./script/build_and_run.sh test` for a complete synthetic example in `outputs/Stage.json` and its native PDFKit proof in `outputs/Stage.pdf`. Copy the example elsewhere before editing. The tests regenerate these files.

## Editing

Use a JSON editor or exporter to set stage notation. Close the chart in the app before editing the file externally. The Mac editor displays visible bars and edits the underlying chords and row cues. A timed bar needs the same number of chords as weights. Row edits must preserve all references and any confirmed traversal. Duplicating a row gives it a new ID and copies visibility and timing. Links stay with the original. Revisit the music after moving a relative measure copy.

## Format

The top level contains `schemaVersion` (integer 1), `chart` (the [original score object](../README.md#json-format-for-exporters)) and `stage` (below). Inside `chart`, keep row sections empty and both flags false. Unknown fields or unsupported versions prevent opening. Old versions cannot read this envelope.

An anchor like `{"rowID":"00000000-0000-4000-8000-000000000001","slot":1}` refers to the **second** slot of that row. A range contains inclusive `start` and `end` anchors. Use the actual row UUID in both. These are the required fields of `stage`. Use empty arrays or an empty object when unused.

| Field | Meaning |
| --- | --- |
| `visibleSlotsByRow` | Object keyed by uppercase row UUID. Each value is a visible prefix length of 1–4, default 4. Hidden slots must be empty. A visible blank counts as a bar. |
| `landmarks` | Array of unique UUID `id`, anchor `at` and string `label` records. A name used at multiple sites gets its written bar number in the box and list. |
| `visits` | Ordered records with `landmarkID` and string `instruction` (possibly empty). Reuse IDs for return visits. A visit alone creates no repeat. |
| `repeats` | Each record has a `common` range, total `plays` (2–128) and `endings` array. Loops cannot overlap or nest. |
| `chordTiming` | Each record has an anchor `at` and positive integer `weights`, one per chord. For example, `[2,1,1]` places three changes at 0, ½ and ¾. Omit the record for equal spacing. |
| `pageStarts` | Anchors where a new page must begin. A break across a repeat or jump, or inside a measure copy, fails validation. |

### Repeat example

In the sample, common bars 2–4 lead to first ending 5–6, then second ending 7. The return sign belongs at 6. After bar 1 the player reads **2 3 4 5 6 → 2 3 4 7**.

Use an empty endings array for a simple repeat. For alternatives supply exactly two adjacent ranges immediately after the common bars. Each has `range`, an array of `passes` and a Boolean `closed` for the right hook. The first must close and cover all returning passes in order. The second covers only the final pass and may be open. For three plays use `[1,2]` then `[3]`. A measure-copy group stays together across range boundaries and reflow.

### Optional fields

- `cues` holds records with `at` and `text`. Use one cue per bar, including the existing row cue on its first bar.
- `sourceBars` holds records with `at` and positive `number` to preserve source gaps independently of printed numbers.
- `confirmedTrace` lists every played anchor in order, including repeats. Supply it only after checking the arrangement. The renderer checks it against traversal and checks a nonempty form against every encountered landmark. An absent trace produces a review warning.
- `navigation` requires a confirmed trace. Each record has an `after` anchor with a visible cue, a positive one-based `encounter` and a `kind`. Use `stop` or `fine` without a target, `daCapo` targeting the first bar, `dalSegno` targeting an earlier bar or `toCoda` targeting a later bar. Each jump resumes at the first occurrence of its `target` anchor in expanded repeat order. Add visible destination cues yourself. Unreachable directions fail validation. Traversal is limited to 100,000 bars. Plain text never triggers a jump.

## Print check

Stage pages measure 210 × 297 mm. Chords use 14 pt type and cues use 12 pt. Dense bars can move onto a shorter system. If a bar or the complete form with its last system cannot fit, export reports an error. Review page-turn warnings in the preview or CLI. Check printer margins and select A4 at 100% before printing. Preview auto-fit alone cannot establish reading size.
