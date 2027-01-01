## How the generated controls and modifiers write a value for the host, and read what it sends back
## (packages/ui/host/RocControl.swift reads and writes the same words).
import view.View
import Ui
import Values

ControlWords := [].{

	## A day of the calendar.
	Day : { year : I64, month : I64, day : I64 }

	## A column of a grid, or a row: as wide as there is room for, of a width in points, or as many as fit, each at
	## least that wide.
	Track : [Flexible, Fixed(F64), Adaptive(F64)]

	## The address of something on the web or the device (a `URL`), which is one: `parse` makes it.
	Address :: { words : Str }.{
		is_eq : _

		## `words` as an address: a scheme (`https:`), then no character an address cannot have.
		parse : Str -> Try(ControlWords.Address, [NotAnAddress])
		parse = |words| if (is_address(words)) Ok({ words: words }) else Err(NotAnAddress)

		to_str : ControlWords.Address -> Str
		to_str = |held| held.words
	}

	address : ControlWords.Address -> Str
	address = |held| held.to_str()

	## An option's attribute; none when the app leaves it to SwiftUI.
	given : Str, [Default, Given(a)], (a -> Str) -> List(View.Attr)
	given = |name, option, word|
		match option {
			Default => []
			Given(value) => [(name, word(value))]
		}

	flag : Bool -> Str
	flag = |on| if (on) "true" else "false"

	range : { from : F64, to : F64 } -> Str
	range = |{ from, to }| "${from.to_str()} ${to.to_str()}"

	times : { from : I64, to : I64 } -> Str
	times = |{ from, to }| "${from.to_str()} ${to.to_str()}"

	colours : List(Ui.Color) -> Str
	colours = |all| Str.join_with(all.map(Ui.color_word), " ")

	tracks : List(ControlWords.Track) -> Str
	tracks = |all|
		Str.join_with(
			all.map(
				|track|
					match track {
						Flexible => "flexible"
						Fixed(points) => "fixed:${points.to_str()}"
						Adaptive(points) => "adaptive:${points.to_str()}"
					},
			),
			" ",
		)

	## The choices, each with the end of its line: one choice of no words is still one.
	choices : List(Str) -> Str
	choices = |all| {
		if all.any(|choice| choice.contains("\n")) {
			crash "a choice is one line"
		}
		Str.join_with(all.map(|choice| "${choice}\n"), "")
	}

	days : List(ControlWords.Day) -> Str
	days = |all| Str.join_with(all.map(|{ year, month, day }| "${year.to_str()}-${month.to_str()}-${day.to_str()}"), " ")

	## The number the host sent, which it writes as Swift does.
	number_from : Str -> F64
	number_from = |sent|
		match F64.from_str(sent) {
			Ok(number) => number
			Err(_) => crash "contract: the host sent the number ${sent}"
		}

	time_from : Str -> I64
	time_from = |sent|
		match I64.from_str(sent) {
			Ok(seconds) => seconds
			Err(_) => crash "contract: the host sent the time ${sent}"
		}

	days_from : Str -> List(ControlWords.Day)
	days_from = |sent|
		sent.split_on(" ").keep_if(|word| !word.is_empty()).map(
			|word|
				match word.split_on("-").map(I64.from_str) {
					[Ok(year), Ok(month), Ok(day)] => { year, month, day }
					_ => crash "contract: the host sent the day ${word}"
				},
		)

	## A colour the person picked: `clear`, `RRGGBB`, or `RRGGBB` and a whole percentage from 1 to 99.
	colour_from : Str -> Ui.Color
	colour_from = |sent|
		match sent.split_on(":") {
			["clear"] => Clear
			[colour] => Adaptive({ light: hex(colour), dark: hex(colour) })
			[colour, share] =>
				match Values.Percent.from_u8(percent(share)) {
					Ok(opacity) => Translucent({ light: hex(colour), dark: hex(colour), opacity })
					Err(_) => crash "contract: the host sent the colour ${sent}"
				}
			_ => crash "contract: the host sent the colour ${sent}"
		}
}

## Every one that is, Foundation's `URL` takes too, which the host makes of it.
is_address : Str -> Bool
is_address = |words|
	match words.split_on(":") {
		[scheme, rest, ..] => is_scheme(scheme.to_utf8()) and !rest.is_empty() and rest != "//" and words.to_utf8().all(is_address_byte) and percents_hold(words) and port_holds(words)
		_ => Bool.False
	}

is_scheme : List(U8) -> Bool
is_scheme = |bytes|
	match bytes {
		[first, .. as rest] => is_letter(first) and rest.all(|b| is_letter(b) or is_digit(b) or b == '+' or b == '-' or b == '.')
		[] => Bool.False
	}

is_letter : U8 -> Bool
is_letter = |b| (b >= 'a' and b <= 'z') or (b >= 'A' and b <= 'Z')

is_digit : U8 -> Bool
is_digit = |b| b >= '0' and b <= '9'

is_address_byte : U8 -> Bool
is_address_byte = |b| is_letter(b) or is_digit(b) or "-._~:/?#@!$&'()*+,;=%".to_utf8().contains(b)

## Each `%` is before two hex digits.
percents_hold : Str -> Bool
percents_hold = |words|
	words.split_on("%").drop_first(1).all(
		|after|
			match after.to_utf8() {
				[a, b, ..] => is_hex(a) and is_hex(b)
				_ => Bool.False
			},
	)

is_hex : U8 -> Bool
is_hex = |b| is_digit(b) or (b >= 'a' and b <= 'f') or (b >= 'A' and b <= 'F')

## After `//`, a host and its port, if it says one, which is a number.
port_holds : Str -> Bool
port_holds = |words|
	match words.split_on("//") {
		[scheme, rest, ..] if scheme.ends_with(":") and !scheme.contains("/") => {
			site = rest.split_on("/").first() ?? ""
			place = (site.split_on("?").first() ?? "").split_on("#").first() ?? ""
			match (place.split_on("@").last() ?? "").split_on(":") {
				[_] => Bool.True
				[host, port] => !host.is_empty() and port.to_utf8().all(is_digit) and U16.from_str(port).is_ok()
				_ => Bool.False
			}
		}
		_ => Bool.True
	}

expect ["https://example.com/a?b=c%20d#e", "http://127.0.0.1:8080", "mailto:a@b.com", "tel:+49"].all(is_address)
expect !["", "picture.png", "https:", "https://", "https://a b", "https://a:b", "https://a:+80", "https://a:8_080", "https://a%2", "://a", "https://a/[1]"].any(is_address)

percent : Str -> U8
percent = |sent|
	match U8.from_str(sent) {
		Ok(number) => number
		Err(_) => crash "contract: the host sent the number ${sent}"
	}

hex : Str -> U32
hex = |digits| digits.to_utf8().fold(0, |sum, byte| sum * 16 + (if (byte >= 'a') byte - 'a' + 10 else byte - '0').to_u32())

expect hex("00ff1a") == 0x00ff1a
expect ControlWords.colour_from("00ff1a") == Adaptive({ light: 0x00ff1a, dark: 0x00ff1a })
expect ControlWords.days_from(ControlWords.days([{ year: 2026, month: 12, day: 31 }])) == [{ year: 2026, month: 12, day: 31 }]
expect ControlWords.days_from("") == []
