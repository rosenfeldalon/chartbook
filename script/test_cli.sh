#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
dir=$(mktemp -d "$PWD/work/cli.XXXXXX")
cli="$PWD/outputs/chartbook"
cd "$dir"
"$cli" new song.json "Study" "Band" 'Bb F/A|Gm||F' 'C|G|Am|F'
"$cli" pdf song.json song.pdf
test "$(head -c 5 song.pdf)" = '%PDF-'
if "$cli" new bad.json Song Band 'C|F'; then exit 1; fi
if "$cli" pdf song.json song.pdf; then exit 1; fi
echo '{"title":"","artist":"","meter":"4/4","lines":[]}' > invalid.json
if "$cli" pdf invalid.json bad.pdf; then exit 1; fi
test ! -e bad.pdf
echo "CLI checks passed"
cp song.json original.json
"$cli" transpose song.json higher.json 2 flats
cmp original.json song.json
test "$(plutil -extract lines.0.bars.0 raw higher.json)" = 'C G/B'
"$cli" pdf higher.json higher.pdf
if "$cli" transpose song.json song.json 2 flats; then exit 1; fi
cmp original.json song.json
echo "Transposition checks passed"

"$cli" new repeats.json Study Band 'Bbmaj7/D|%|%2|' '%4|||'
"$cli" transpose repeats.json raised.json 2 sharps 2>warnings.txt
test ! -s warnings.txt
test "$(plutil -extract lines.0.bars.0 raw raised.json)" = 'Cmaj7/E'
test "$(plutil -extract lines.0.bars.1 raw raised.json)" = '%'
test "$(plutil -extract lines.0.bars.2 raw raised.json)" = '%2'
test "$(plutil -extract lines.1.bars.0 raw raised.json)" = '%4'
"$cli" pdf raised.json raised.pdf
test "$(head -c 5 raised.pdf)" = '%PDF-'
echo "Repeat and transpose checks passed"

"$cli" stage-copy song.json stage.json
cmp original.json song.json
test "$(plutil -extract schemaVersion raw stage.json)" = 1
"$cli" transpose stage.json stage-higher.json 2 flats
test "$(plutil -extract chart.lines.0.bars.0 raw stage-higher.json)" = 'C G/B'
"$cli" pdf stage-higher.json stage.pdf
test "$(head -c 5 stage.pdf)" = '%PDF-'
if "$cli" stage-copy song.json stage.json; then exit 1; fi
cp stage.json unsupported.json
plutil -replace schemaVersion -integer 99 unsupported.json
plutil -convert json unsupported.json
if "$cli" pdf unsupported.json rejected.pdf; then exit 1; fi
cp song.json extra.json
plutil -insert lines.0.unknown -bool true extra.json
plutil -convert json extra.json
if "$cli" transpose extra.json unsafe.json 1 sharps; then exit 1; fi
test ! -e unsafe.json
test ! -e rejected.pdf
echo "Stage copy and compatibility checks passed"
