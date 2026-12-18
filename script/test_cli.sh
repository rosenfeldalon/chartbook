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
