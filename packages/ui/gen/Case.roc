## Swift's names as Roc tags, Swift cases, wire words and Roc snake_case names.
##
## Part of the generator of packages/ui's vocabulary, which is cut down from Luke Boswell's
## roc-native-macos, platform/Ui.roc at 1b4142f
## (https://github.com/lukewilliamboswell/roc-native-macos; Copyright © 2026 Luke Boswell;
## Universal Permissive License v1.0, UPL-1.0, LICENSES/UPL-1.0.txt).
Case := [].{

	## A Swift name as a Roc tag: `largeTitle` is `LargeTitle`.
	tag : Str -> Str
	tag = |name| with_first(name, upper)

	## A Swift name as a wire word: `largeTitle` is `large-title`, `title2` is `title2`.
	word : Str -> Str
	word = |name| split_words(name, '-')

	## A Roc tag as a Swift case: `FirstBaseline` is `firstBaseline`.
	swift_case : Str -> Str
	swift_case = |name| with_first(name, lower)

	## A Roc snake_case name as a Swift name: `text_area` is `textArea`.
	camel : Str -> Str
	camel = |name| {
		var $out = []
		var $up = Bool.False
		for byte in name.to_utf8() {
			if byte == '_' {
				$up = Bool.True
			} else {
				$out = $out.append(if ($up) upper(byte) else byte)
				$up = Bool.False
			}
		}
		Str.from_utf8_lossy($out)
	}

	## A Roc type's name as a snake_case Roc name: `VerticalAlign` is `vertical_align`.
	snake : Str -> Str
	snake = |name| split_words(name, '_')
}

## The name with its first byte changed.
with_first : Str, (U8 -> U8) -> Str
with_first = |name, change|
	match name.to_utf8() {
		[first, .. as rest] => Str.from_utf8_lossy(List.concat([change(first)], rest))
		[] => name
	}

## Each capital after the first byte becomes the separator and its lowercase; a capital first
## byte becomes its lowercase alone.
split_words : Str, U8 -> Str
split_words = |name, separator| {
	var $out = []
	for byte in name.to_utf8() {
		$out =
			if byte >= 'A' and byte <= 'Z' {
				if ($out.is_empty()) [lower(byte)] else $out.concat([separator, lower(byte)])
			} else {
				$out.append(byte)
			}
	}
	Str.from_utf8_lossy($out)
}

upper : U8 -> U8
upper = |byte| if (byte >= 'a' and byte <= 'z') byte - 32 else byte

lower : U8 -> U8
lower = |byte| if (byte >= 'A' and byte <= 'Z') byte + 32 else byte

expect Case.tag("largeTitle") == "LargeTitle"
expect Case.tag("title2") == "Title2"
expect Case.word("largeTitle") == "large-title"
expect Case.word("title2") == "title2"
expect Case.word("firstTextBaseline") == "first-text-baseline"
expect Case.swift_case("FirstBaseline") == "firstBaseline"
expect Case.snake("VerticalAlign") == "vertical_align"
expect Case.snake("ButtonRole") == "button_role"
expect Case.camel("text_area") == "textArea"
expect Case.camel("button") == "button"
