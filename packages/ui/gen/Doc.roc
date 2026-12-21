## A doc comment's text wrapped as the hand-written ones are: each line its indent, its marker
## (`##`, `///`) and as many words as fit in 96 columns, a tab counted as 4.
##
## Part of the generator of packages/ui's vocabulary, which is cut down from Luke Boswell's
## roc-native-macos, platform/Ui.roc at 1b4142f
## (https://github.com/lukewilliamboswell/roc-native-macos; Copyright © 2026 Luke Boswell;
## Universal Permissive License v1.0, UPL-1.0, LICENSES/UPL-1.0.txt).
Doc := [].{

	## `text` as doc lines, each `indent`, `marker`, a space and words, ending in a newline. A
	## word longer than a line has a line of its own.
	lines : Str, Str, Str -> Str
	lines = |indent, marker, text| {
		start = "${indent}${marker}"
		room = width - columns(start)
		var $out = []
		var $line = ""
		for word in text.split_on(" ").keep_if(|w| !w.is_empty()) {
			$line =
				if $line.is_empty() {
					word
				} else if columns(" ${$line} ${word}") <= room {
					"${$line} ${word}"
				} else {
					$out = $out.append($line)
					word
				}
		}
		Str.join_with($out.append($line).map(|l| "${start} ${l}\n"), "")
	}
}

## The widest a doc line may be.
width : U64
width = 96

## A text's columns: a tab is 4, any other byte of a code point 1.
columns : Str -> U64
columns = |text|
	text.to_utf8().fold(
		0,
		|sum, byte|
			if byte == '\t' {
				sum + 4
			} else if byte >= 0x80 and byte < 0xC0 {
				sum
			} else {
				sum + 1
			},
	)

expect Doc.lines("\t", "##", "A weight.") == "\t## A weight.\n"
expect
	Doc.lines("\t", "##", "From `min` to `max` lines. Only `LineBounds.from_bounds` makes one, so none has its min above its max (a range the host refuses). (SwiftUI's `ClosedRange<Int>`.)")
		==
		\\	## From `min` to `max` lines. Only `LineBounds.from_bounds` makes one, so none has its min
		\\	## above its max (a range the host refuses). (SwiftUI's `ClosedRange<Int>`.)
		\\
expect
	Doc.lines("\t", "##", "How many lines a text area shows. (SwiftUI's `lineLimit(_:)`: `Default` is `nil`, sent as no `lines`.)")
		==
		\\	## How many lines a text area shows. (SwiftUI's `lineLimit(_:)`: `Default` is `nil`, sent as
		\\	## no `lines`.)
		\\
expect Doc.lines("    ", "///", "`a`.") == "    /// `a`.\n"
