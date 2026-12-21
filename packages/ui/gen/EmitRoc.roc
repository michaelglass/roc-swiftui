## The Roc side of the resolved value types: each a union in Values.roc, and the function that
## turns it into its wire word.
##
## Part of the generator of packages/ui's vocabulary, which is cut down from Luke Boswell's
## roc-native-macos, platform/Ui.roc at 1b4142f
## (https://github.com/lukewilliamboswell/roc-native-macos; Copyright © 2026 Luke Boswell;
## Universal Permissive License v1.0, UPL-1.0, LICENSES/UPL-1.0.txt).
import Case
import Doc
import Resolve
import Spec

EmitRoc := [].{

	## `Sent`, the unions and their `*_word` functions, then each modifier's types and its
	## `*_word`, then each points union the elements use and its `*_word`, as the body of
	## `Values := [].{ … }`, each block indented one tab, a blank line between blocks, its doc
	## wrapped at 96 columns.
	values : List(Resolve.Union), List(Resolve.Modifier), List(Resolve.Points) -> Str
	values = |unions, modifiers, points| Str.join_with([sent].concat(unions.map(union)).concat(modifiers.join_map(modifier)).concat(points.map(points_union)), "\n")

	## Elements.roc after its header: its imports, then each element's props, its `*_attrs` and
	## its builder, in `Elements := [].{ … }`, a blank line between blocks.
	elements : List(Resolve.Element) -> Str
	elements = |resolved| {
		blocks = resolved.join_map(|e| [props(e), attrs(e), builder(e)])
		"import tree.Tree\nimport Ui\nimport Values\n\nElements := [].{\n${Str.join_with(blocks, "\n")}}\n"
	}
}

## `Values.Sent`: a word, or no attribute (`Values` cannot name `Ui.AttrName`, so Ui pairs the
## word with its name).
sent : Str
sent =
	\\	## A word to send, or none: `NotSent` is a `Default`, which sends no attribute. (Ui pairs
	\\	## the word with its attribute's name.)
	\\	Sent : [Sent(Str), NotSent]
	\\

union : Resolve.Union -> Str
union = |u| {
	word = "${Case.snake(u.roc)}_word"
	(doc, tags, returns, arms) =
		match u.absent {
			AlwaysSent => (
				"${u.doc} (SwiftUI's `${u.swift}`.)",
				u.tags.map(|t| t.tag),
				"Str",
				u.tags.map(|t| "\t\t\t${t.tag} => \"${t.word}\"\n"),
			)
			DefaultSendsNothing => (
				"${u.doc} (SwiftUI's `${u.swift}`: `${Spec.not_set}` is `nil`, sent as no attribute.)",
				[Spec.not_set].concat(u.tags.map(|t| t.tag)),
				"Values.Sent",
				["\t\t\t${Spec.not_set} => NotSent\n"].concat(u.tags.map(|t| "\t\t\t${t.tag} => Sent(\"${t.word}\")\n")),
			)
		}
	"${Doc.lines("\t", "##", doc)}\t${u.roc} : [${Str.join_with(tags, ", ")}]\n\n\t${word} : Values.${u.roc} -> ${returns}\n\t${word} = |value|\n\t\tmatch value {\n${Str.join_with(arms, "")}\t\t}\n"
}

## A modifier's blocks: an always-sent one's struct or whole points, and its word; or a set-only
## one's payload types, then its union and its word.
modifier : Resolve.Modifier -> List(Str)
modifier = |m|
	match m.sending {
		Always(fields) => [edges(m, fields)]
		WhenSent(w) => [whole_points(m, w)]
		WhenSet(set) => set.payloads.map(|p| payload_type(p.shape)).append(when_set(m, set))
	}

## Rule 1, whole points: a struct of `U32` fields, each 0 unless named, and its word, the
## fields' decimal digits one space apart.
edges : Resolve.Modifier, Resolve.Fields -> Str
edges = |m, f| {
	word = "${Case.snake(f.roc)}_word"
	fields = Str.join_with(f.fields.map(|name| "${name} : U32 ?? 0"), ", ")
	reads = Str.join_with(f.fields.map(|name| "value.${name}"), ", ")
	doc = Doc.lines("\t", "##", "${m.doc} (SwiftUI's `${f.swift}`, sent as `${m.attr}`: each field whole points.)")
	"${doc}\t${f.roc} := { ${fields} }\n\n\t${word} : Values.${f.roc} -> Str\n\t${word} = |value| Str.join_with([${reads}].map(|n| n.to_str()), \" \")\n"
}

## Rule 15, whole points at least `least`: an opaque `U32`, made only by its `from_points`,
## and its word, the bare digits.
whole_points : Resolve.Modifier, Resolve.WholePoints -> Str
whole_points = |m, w| {
	least = w.least.to_str()
	word = "${Case.snake(w.roc)}_word"
	doc = Doc.lines("\t", "##", "${m.doc} Only `${w.roc}.from_points` makes one, so none is below ${least}. (SwiftUI's `${m.swift}`, sent as `${m.attr}`: whole points, at least ${least}.)")
	Str.join_with(
		[
			"${doc}\t${w.roc} :: { points : U32 }.{\n",
			"\t\tis_eq : _\n\n",
			"\t\t## `points`, if at least ${least}.\n",
			"\t\tfrom_points : U32 -> Try(Values.${w.roc}, [BelowLeast])\n",
			"\t\tfrom_points = |points|\n",
			"\t\t\tif points >= ${least} {\n",
			"\t\t\t\tOk({ points: points })\n",
			"\t\t\t} else {\n",
			"\t\t\t\tErr(BelowLeast)\n",
			"\t\t\t}\n\n",
			"\t\t## The points.\n",
			"\t\tto_points : Values.${w.roc} -> U32\n",
			"\t\tto_points = |held| held.points\n",
			"\t}\n\n",
			"\t${word} : Values.${w.roc} -> Str\n",
			"\t${word} = |value| value.to_points().to_str()\n",
		],
		"",
	)
}

## A payload's type: rule 2's percent, or a range of whole lines.
payload_type : [Fraction({ roc : Str, host : Str }), WholeRange({ roc : Str })] -> Str
payload_type = |shape|
	match shape {
		Fraction({ roc, .. }) => {
			doc = Doc.lines("\t", "##", "A share above none and below all, as a whole percentage from 1 to 99. Only `${roc}.from_u8` makes one, so none is 0 (nothing) or 100 (all, which is no change); the host refuses both. (SwiftUI's `Double` from 0 to 1, exclusive.)")
			Str.join_with(
				[
					"${doc}\t${roc} :: { percent : U8 }.{\n",
					"\t\tis_eq : _\n\n",
					"\t\t## `percent`, if it is from 1 to 99.\n",
					"\t\tfrom_u8 : U8 -> Try(Values.${roc}, [NotAPercent])\n",
					"\t\tfrom_u8 = |percent|\n",
					"\t\t\tif percent >= 1 and percent <= 99 {\n",
					"\t\t\t\tOk({ percent: percent })\n",
					"\t\t\t} else {\n",
					"\t\t\t\tErr(NotAPercent)\n",
					"\t\t\t}\n\n",
					"\t\t## The whole percentage.\n",
					"\t\tto_u8 : Values.${roc} -> U8\n",
					"\t\tto_u8 = |held| held.percent\n",
					"\t}\n",
				],
				"",
			)
		}
		WholeRange({ roc }) => {
			doc = Doc.lines("\t", "##", "From `min` to `max` lines. Only `${roc}.from_bounds` makes one, so none has its min above its max (a range the host refuses). (SwiftUI's `ClosedRange<Int>`.)")
			Str.join_with(
				[
					"${doc}\t${roc} :: { min : U32, max : U32 }.{\n",
					"\t\tis_eq : _\n\n",
					"\t\t## The lines from `min` to `max`, if `min` is not above `max`.\n",
					"\t\tfrom_bounds : { min : U32, max : U32 } -> Try(Values.${roc}, [MinAboveMax])\n",
					"\t\tfrom_bounds = |bounds|\n",
					"\t\t\tif bounds.min > bounds.max {\n",
					"\t\t\t\tErr(MinAboveMax)\n",
					"\t\t\t} else {\n",
					"\t\t\t\tOk({ min: bounds.min, max: bounds.max })\n",
					"\t\t\t}\n\n",
					"\t\t## The fewest lines.\n",
					"\t\tmin : Values.${roc} -> U32\n",
					"\t\tmin = |bounds| bounds.min\n\n",
					"\t\t## The most lines.\n",
					"\t\tmax : Values.${roc} -> U32\n",
					"\t\tmax = |bounds| bounds.max\n",
					"\t}\n",
				],
				"",
			)
		}
	}

## Rule 3: a set-only modifier's union, `Default` first, and its word: none for `Default`, else
## the tag's word, `:`, then its payload's words joined by `:`.
when_set : Resolve.Modifier, Resolve.WhenSet -> Str
when_set = |m, set| {
	nil = match set.on_nil {
		NilOverload(_) => "`nil`"
		NotApplied => "none applied"
	}
	sent_union(
		"${m.doc} (SwiftUI's `${m.swift.drop_prefix("View.")}`: `${Spec.not_set}` is ${nil}, sent as no `${m.attr}`.)",
		set.roc,
		set.payloads.map(|p| { tag: "${p.tag}(Values.${payload_roc(p.shape)})", pattern: "${p.tag}(${binding(p.shape)})", word: "\"${Case.word(Case.swift_case(p.tag))}:${payload_word(p.shape)}\"" }),
	)
}

## Rule 6: a `CGFloat?` as a union, its not-set tag first, and its word: none for that tag,
## else its whole points, bare.
points_union : Resolve.Points -> Str
points_union = |p|
	sent_union(
		"Whole points, or not set. (SwiftUI's `CGFloat?`: `${Spec.not_set}` is `nil`, sent as no attribute; `${p.tag}` sends its points bare.)",
		p.roc,
		[{ tag: "${p.tag}(U32)", pattern: "${p.tag}(points)", word: "points.to_str()" }],
	)

## A union whose first tag, `Default`, is not set, and its word: `NotSent` for `Default`, else
## `Sent` with each tag's word (a Roc expression over the names its pattern binds).
sent_union : Str, Str, List({ tag : Str, pattern : Str, word : Str }) -> Str
sent_union = |doc, roc, tags| {
	word = "${Case.snake(roc)}_word"
	declared = Str.join_with([Spec.not_set].concat(tags.map(|t| t.tag)), ", ")
	arms = Str.join_with(tags.map(|t| "\t\t\t${t.pattern} => Sent(${t.word})\n"), "")
	"${Doc.lines("\t", "##", doc)}\t${roc} : [${declared}]\n\n\t${word} : Values.${roc} -> Values.Sent\n\t${word} = |value|\n\t\tmatch value {\n\t\t\t${Spec.not_set} => NotSent\n${arms}\t\t}\n"
}

## An element's props: each field, its type and its default.
props : Resolve.Element -> Str
props = |e| {
	fields = Str.join_with(e.fields.map(|f| "\t\t${field_name(f)} : ${field_type(f)} ?? ${field_default(f)},\n"), "")
	"${Doc.lines("\t", "##", "${e.doc} (SwiftUI's `${e.swift}`.)")}\t${e.props} := {\n${fields}\t}\n"
}

## An element's `*_attrs`: each field's attributes, in order, joined by `concat` (a field that
## sends none, `[]`, is left out).
attrs : Resolve.Element -> Str
attrs = |e| {
	name = "${e.builder}_attrs"
	body = match e.fields.map(field_attrs).keep_if(|a| a != "[]") {
		[] => "[]"
		[first, .. as rest] => Str.join_with([first].concat(rest.map(|a| "\n\t\t\t.concat(${a})")), "")
	}
	# A props of no field sends nothing, and names no `p`.
	param = if (body == "[]") "_p" else "p"
	"\t## The attributes `${e.builder}` sends.\n\t${name} : Elements.${e.props} -> List(Ui.Attr)\n\t${name} = |${param}|\n\t\t${body}\n"
}

## An element's builder, its parameters by part: its title (`Titled`), its arguments (each a
## `Str` by its label in snake_case, rule 16), its bound value (`Binds`), its props, the message
## its closure or binding sends (`msg`, or `made` of a new value), its children (`Holds`, rule
## 9). It draws its tag, its attributes (its arguments' first, then a binding's value, rule 14,
## then its props'), its listeners (a tap on its closure's word, rule 10; a change on its
## binding's) and its children or title as a text child (rule 11). One that sends has an inert
## twin, `_inert`, whose closure sends nothing.
builder : Resolve.Element -> Str
builder = |e| {
	props_attrs = "Elements.${e.builder}_attrs(props)"
	(title_type, title_name, children) =
		match e.shows {
			Holds => ([], [], "kids")
			Titled(_) => (["Str"], ["title"], "[Text(title)]")
			Bare => ([], [], "[]")
		}
	(kids_type, kids_name) =
		match e.shows {
			Holds => (["List(Tree.Node(msg))"], ["kids"])
			Titled(_) | Bare => ([], [])
		}
	# Rule 16: each argument a `Str`, by its label in snake_case, sent before the props'
	# attributes.
	given = e.arguments.map(|a| (Case.snake(a.label), a.attr))
	signature = |bound, told| {
		types = title_type.concat(given.map(|_| "Str")).concat(bound.map(|(t, _)| t)).concat(["Elements.${e.props}"]).concat(told.map(|(t, _)| t)).concat(kids_type)
		names = title_name.concat(given.map(|(n, _)| n)).concat(bound.map(|(_, n)| n)).concat(["props"]).concat(told.map(|(_, n)| n)).concat(kids_name)
		(Str.join_with(types, ", "), Str.join_with(names, ", "))
	}
	# The attributes: what it is given and its bound value (as pairs), then its props'.
	sent_attrs = |pairs|
		if pairs.is_empty() {
			"Ui.tree_attrs(${props_attrs})"
		} else {
			"Ui.tree_attrs([${Str.join_with(pairs, ", ")}].concat(${props_attrs}))"
		}
	given_pairs = given.map(|(n, attr)| "(${attr}, ${n})")
	doc = Doc.lines("\t", "##", e.builder_doc)
	match e.tells {
		Silent => {
			(types, names) = signature([], [])
			"${doc}\t${e.builder} : ${types} -> Tree.Node(msg)\n\t${e.builder} = |${names}| Tree.element(\"${e.tag}\", ${sent_attrs(given_pairs)}, ${children})\n"
		}
		Sends(sends) => {
			word = Case.word(sends.label)
			(types, names) = signature([], [("msg", "msg")])
			(inert_types, inert_names) = signature([], [])
			tree_attrs = sent_attrs(given_pairs)
			heard = "${doc}\t${e.builder} : ${types} -> Tree.Node(msg)\n\t${e.builder} = |${names}| Tree.hearing(\"${e.tag}\", ${tree_attrs}, [Tree.tap(\"${word}\", msg)], ${children})\n"
			inert = "${Doc.lines("\t", "##", "As `${e.builder}`, but its `${sends.label}` sends no message.")}\t${e.builder}_inert : ${inert_types} -> Tree.Node(msg)\n\t${e.builder}_inert = |${inert_names}| Tree.hearing(\"${e.tag}\", ${tree_attrs}, [Tree.inert(\"${word}\")], ${children})\n"
			"${heard}\n${inert}"
		}
		Binds(b) => {
			word = Case.word(b.label)
			(value_type, value_word, heard) =
				match b.value {
					Text => ("Str", "value", "made")
					Flag => ("Bool", "Ui.bool_word(value)", "|sent| made(Ui.bool_of_word(sent))")
				}
			(types, names) = signature([(value_type, "value")], [("(${value_type} -> msg)", "made")])
			bound_attrs = sent_attrs(given_pairs.append("(${Case.tag(b.label)}, ${value_word})"))
			"${doc}\t${e.builder} : ${types} -> Tree.Node(msg)\n\t${e.builder} = |${names}| Tree.hearing(\"${e.tag}\", ${bound_attrs}, [Tree.typed(\"${word}\", ${heard})], ${children})\n"
		}
	}
}

field_name : Resolve.Field -> Str
field_name = |f|
	match f {
		Param({ field, .. }) | Ours({ field, .. }) => field
	}

field_type : Resolve.Field -> Str
field_type = |f|
	match f {
		Param({ value: Value(u), .. }) => "Values.${u.roc}"
		Param({ value: Points(p), .. }) => "Values.${p.roc}"
		Ours({ roc, .. }) => roc
	}

field_default : Resolve.Field -> Str
field_default = |f|
	match f {
		Param({ default, .. }) | Ours({ default, .. }) => default
	}

## A field's attributes as a Roc expression over the props `p`: a value always sent is one
## pair; one that may be not set, or points, goes through `Ui.sent`; ours is the spec's.
field_attrs : Resolve.Field -> Str
field_attrs = |f|
	match f {
		Param({ field, attr, value: Value(u), .. }) =>
			match u.absent {
				AlwaysSent => "[(${attr}, Values.${Case.snake(u.roc)}_word(p.${field}))]"
				DefaultSendsNothing => "Ui.sent(${attr}, Values.${Case.snake(u.roc)}_word(p.${field}))"
			}
		Param({ field, attr, value: Points(pts), .. }) => "Ui.sent(${attr}, Values.${Case.snake(pts.roc)}_word(p.${field}))"
		Ours({ attrs: text, .. }) => text
	}

payload_roc : [Fraction({ roc : Str, host : Str }), WholeRange({ roc : Str })] -> Str
payload_roc = |shape|
	match shape {
		Fraction({ roc, .. }) | WholeRange({ roc }) => roc
	}

## The name a payload is bound to in its arm.
binding : [Fraction({ roc : Str, host : Str }), WholeRange({ roc : Str })] -> Str
binding = |shape|
	match shape {
		Fraction(_) => "share"
		WholeRange(_) => "range"
	}

## A payload's words, joined by `:`, inside a string.
payload_word : [Fraction({ roc : Str, host : Str }), WholeRange({ roc : Str })] -> Str
payload_word = |shape|
	match shape {
		Fraction(_) => "\${share.to_u8().to_str()}"
		WholeRange(_) => "\${range.min().to_str()}:\${range.max().to_str()}"
	}

weight_union : Resolve.Union
weight_union = { roc: "Weight", host: "Weight", swift: "Font.Weight", doc: "A weight.", tags: [{ tag: "Semibold", word: "semibold", swift: "semibold", spelling: Bare }, { tag: "Bold", word: "bold", swift: "bold", spelling: Bare }, { tag: "Heavy", word: "heavy", swift: "heavy", spelling: Bare }], absent: AlwaysSent }

style_union : Resolve.Union
style_union = { roc: "TextStyle", host: "TextStyle", swift: "Font.TextStyle", doc: "A text style.", tags: [{ tag: "LargeTitle", word: "large-title", swift: "largeTitle", spelling: Bare }, { tag: "Body", word: "body", swift: "body", spelling: Bare }], absent: AlwaysSent }

expect
	union(weight_union)
		==
		\\	## A weight. (SwiftUI's `Font.Weight`.)
		\\	Weight : [Semibold, Bold, Heavy]
		\\
		\\	weight_word : Values.Weight -> Str
		\\	weight_word = |value|
		\\		match value {
		\\			Semibold => "semibold"
		\\			Bold => "bold"
		\\			Heavy => "heavy"
		\\		}
		\\

expect
	EmitRoc.values([weight_union, style_union], [], [])
		==
		\\	## A word to send, or none: `NotSent` is a `Default`, which sends no attribute. (Ui pairs
		\\	## the word with its attribute's name.)
		\\	Sent : [Sent(Str), NotSent]
		\\
		\\	## A weight. (SwiftUI's `Font.Weight`.)
		\\	Weight : [Semibold, Bold, Heavy]
		\\
		\\	weight_word : Values.Weight -> Str
		\\	weight_word = |value|
		\\		match value {
		\\			Semibold => "semibold"
		\\			Bold => "bold"
		\\			Heavy => "heavy"
		\\		}
		\\
		\\	## A text style. (SwiftUI's `Font.TextStyle`.)
		\\	TextStyle : [LargeTitle, Body]
		\\
		\\	text_style_word : Values.TextStyle -> Str
		\\	text_style_word = |value|
		\\		match value {
		\\			LargeTitle => "large-title"
		\\			Body => "body"
		\\		}
		\\

expect
	union({ ..weight_union, absent: DefaultSendsNothing })
		==
		\\	## A weight. (SwiftUI's `Font.Weight`: `Default` is `nil`, sent as no attribute.)
		\\	Weight : [Default, Semibold, Bold, Heavy]
		\\
		\\	weight_word : Values.Weight -> Values.Sent
		\\	weight_word = |value|
		\\		match value {
		\\			Default => NotSent
		\\			Semibold => Sent("semibold")
		\\			Bold => Sent("bold")
		\\			Heavy => Sent("heavy")
		\\		}
		\\

line_limit : Resolve.Modifier
line_limit = { swift: "View.lineLimit(_:)", owner: "View", method: "lineLimit", attr: "lines", doc: "How many lines a text area shows.", sending: WhenSet({ roc: "LineLimit", host: "LineLimit", on_nil: NilOverload("Int"), param: "limit", payloads: [{ tag: "Between", shape: WholeRange({ roc: "LineBounds" }) }] }) }

opacity : Resolve.Modifier
opacity = { swift: "View.opacity(_:)", owner: "View", method: "opacity", attr: "opacity", doc: "How much of an element shows over what is behind it.", sending: WhenSet({ roc: "Opacity", host: "Opacity", on_nil: NotApplied, param: "opacity", payloads: [{ tag: "Translucent", shape: Fraction({ roc: "Percent", host: "Percent" }) }] }) }

kerning : Resolve.Modifier
kerning = { swift: "Text.kerning(_:)", owner: "Text", method: "kerning", attr: "kerning", doc: "How far apart.", sending: WhenSent({ roc: "Kerning", host: "Kerning", least: 1, param: "kerning" }) }

padding : Resolve.Modifier
padding = { swift: "View.padding(_:)", owner: "View", method: "padding", attr: "padding", doc: "Each edge of an inset, in points.", sending: Always({ roc: "Edges", host: "Insets", swift: "EdgeInsets", fields: ["top", "leading", "bottom", "trailing"] }) }

expect
	Str.join_with(modifier(line_limit), "\n")
		==
		\\	## From `min` to `max` lines. Only `LineBounds.from_bounds` makes one, so none has its min
		\\	## above its max (a range the host refuses). (SwiftUI's `ClosedRange<Int>`.)
		\\	LineBounds :: { min : U32, max : U32 }.{
		\\		is_eq : _
		\\
		\\		## The lines from `min` to `max`, if `min` is not above `max`.
		\\		from_bounds : { min : U32, max : U32 } -> Try(Values.LineBounds, [MinAboveMax])
		\\		from_bounds = |bounds|
		\\			if bounds.min > bounds.max {
		\\				Err(MinAboveMax)
		\\			} else {
		\\				Ok({ min: bounds.min, max: bounds.max })
		\\			}
		\\
		\\		## The fewest lines.
		\\		min : Values.LineBounds -> U32
		\\		min = |bounds| bounds.min
		\\
		\\		## The most lines.
		\\		max : Values.LineBounds -> U32
		\\		max = |bounds| bounds.max
		\\	}
		\\
		\\	## How many lines a text area shows. (SwiftUI's `lineLimit(_:)`: `Default` is `nil`, sent as
		\\	## no `lines`.)
		\\	LineLimit : [Default, Between(Values.LineBounds)]
		\\
		\\	line_limit_word : Values.LineLimit -> Values.Sent
		\\	line_limit_word = |value|
		\\		match value {
		\\			Default => NotSent
		\\			Between(range) => Sent("between:\${range.min().to_str()}:\${range.max().to_str()}")
		\\		}
		\\

expect
	Str.join_with(modifier(opacity), "\n")
		==
		\\	## A share above none and below all, as a whole percentage from 1 to 99. Only
		\\	## `Percent.from_u8` makes one, so none is 0 (nothing) or 100 (all, which is no change); the
		\\	## host refuses both. (SwiftUI's `Double` from 0 to 1, exclusive.)
		\\	Percent :: { percent : U8 }.{
		\\		is_eq : _
		\\
		\\		## `percent`, if it is from 1 to 99.
		\\		from_u8 : U8 -> Try(Values.Percent, [NotAPercent])
		\\		from_u8 = |percent|
		\\			if percent >= 1 and percent <= 99 {
		\\				Ok({ percent: percent })
		\\			} else {
		\\				Err(NotAPercent)
		\\			}
		\\
		\\		## The whole percentage.
		\\		to_u8 : Values.Percent -> U8
		\\		to_u8 = |held| held.percent
		\\	}
		\\
		\\	## How much of an element shows over what is behind it. (SwiftUI's `opacity(_:)`: `Default`
		\\	## is none applied, sent as no `opacity`.)
		\\	Opacity : [Default, Translucent(Values.Percent)]
		\\
		\\	opacity_word : Values.Opacity -> Values.Sent
		\\	opacity_word = |value|
		\\		match value {
		\\			Default => NotSent
		\\			Translucent(share) => Sent("translucent:\${share.to_u8().to_str()}")
		\\		}
		\\

expect
	modifier(padding)
		==
		[
			\\	## Each edge of an inset, in points. (SwiftUI's `EdgeInsets`, sent as `padding`: each field
			\\	## whole points.)
			\\	Edges := { top : U32 ?? 0, leading : U32 ?? 0, bottom : U32 ?? 0, trailing : U32 ?? 0 }
			\\
			\\	edges_word : Values.Edges -> Str
			\\	edges_word = |value| Str.join_with([value.top, value.leading, value.bottom, value.trailing].map(|n| n.to_str()), " ")
			\\
		]

vertical_align_union : Resolve.Union
vertical_align_union = { roc: "VerticalAlign", host: "VerticalAlign", swift: "VerticalAlignment", doc: "Where a horizontal stack places its children across its height.", tags: [{ tag: "Top", word: "top", swift: "top", spelling: Bare }, { tag: "Center", word: "center", swift: "center", spelling: Bare }, { tag: "FirstTextBaseline", word: "first-text-baseline", swift: "firstTextBaseline", spelling: Bare }], absent: AlwaysSent }

spacing_points : Resolve.Points
spacing_points = { roc: "Spacing", host: "Spacing", tag: "Points", attr: "Spacing" }

hstack : Resolve.Element
hstack = {
	swift: "HStack(alignment:spacing:content:)",
	tag: "ui-hstack",
	builder: "hstack",
	props: "HStackProps",
	doc: "How a horizontal stack lays out its children.",
	builder_doc: "Children side by side, laid out by `props`.",
	fields: [
		Param({ field: "spacing", attr: "Spacing", value: Points(spacing_points), default: "Points(8)" }),
		Ours({ field: "padding", roc: "Ui.Insets", default: "Zero", attrs: "[(Padding, Ui.insets_word(p.padding))]" }),
		Param({ field: "alignment", attr: "Alignment", value: Value(vertical_align_union), default: "Center" }),
		Ours({ field: "distribution", roc: "Ui.Distribution", default: "Gravity", attrs: "[(Distribution, Ui.distribution_word(p.distribution))]" }),
		Ours({ field: "width", roc: "Ui.Length", default: "Auto", attrs: "[]" }),
		Ours({ field: "height", roc: "Ui.Length", default: "Auto", attrs: "Ui.frame_attrs({ width: p.width, height: p.height })" }),
	],
	host_fields: [
		FromParam({ field: "spacing", attr: "Spacing", value: Points(spacing_points), doc: "The room between its children; `nil`, the phone's own." }),
		OursHost({ field: "padding", swift: "Insets", parse: "read.insets(\"padding\")", doc: "The room inside its edges." }),
		FromParam({ field: "alignment", attr: "Alignment", value: Value(vertical_align_union), doc: "How its children line up across." }),
		OursHost({ field: "distribution", swift: "Distribution", parse: "read.word(\"distribution\")", doc: "How it shares its width among its children." }),
		OursHost({ field: "frame", swift: "Frame", parse: "read.frame()", doc: "Its width and height." }),
	],
	arguments: [],
	method: "stack",
	main: { swift: "HStack(alignment:spacing:content:)", view: "HStack", params: [Field({ label: "alignment", field: "alignment", value: Value(vertical_align_union) }), Field({ label: "spacing", field: "spacing", value: Points(spacing_points) }), Builder({ label: "content", generic: "Content" })] },
	shows: Holds,
	tells: Silent,
}

expect
	points_union(spacing_points)
		==
		\\	## Whole points, or not set. (SwiftUI's `CGFloat?`: `Default` is `nil`, sent as no
		\\	## attribute; `Points` sends its points bare.)
		\\	Spacing : [Default, Points(U32)]
		\\
		\\	spacing_word : Values.Spacing -> Values.Sent
		\\	spacing_word = |value|
		\\		match value {
		\\			Default => NotSent
		\\			Points(points) => Sent(points.to_str())
		\\		}
		\\

expect
	EmitRoc.elements([hstack])
		==
		\\import tree.Tree
		\\import Ui
		\\import Values
		\\
		\\Elements := [].{
		\\	## How a horizontal stack lays out its children. (SwiftUI's
		\\	## `HStack(alignment:spacing:content:)`.)
		\\	HStackProps := {
		\\		spacing : Values.Spacing ?? Points(8),
		\\		padding : Ui.Insets ?? Zero,
		\\		alignment : Values.VerticalAlign ?? Center,
		\\		distribution : Ui.Distribution ?? Gravity,
		\\		width : Ui.Length ?? Auto,
		\\		height : Ui.Length ?? Auto,
		\\	}
		\\
		\\	## The attributes `hstack` sends.
		\\	hstack_attrs : Elements.HStackProps -> List(Ui.Attr)
		\\	hstack_attrs = |p|
		\\		Ui.sent(Spacing, Values.spacing_word(p.spacing))
		\\			.concat([(Padding, Ui.insets_word(p.padding))])
		\\			.concat([(Alignment, Values.vertical_align_word(p.alignment))])
		\\			.concat([(Distribution, Ui.distribution_word(p.distribution))])
		\\			.concat(Ui.frame_attrs({ width: p.width, height: p.height }))
		\\
		\\	## Children side by side, laid out by `props`.
		\\	hstack : Elements.HStackProps, List(Tree.Node(msg)) -> Tree.Node(msg)
		\\	hstack = |props, kids| Tree.element("ui-hstack", Ui.tree_attrs(Elements.hstack_attrs(props)), kids)
		\\}
		\\

role_union : Resolve.Union
role_union = { roc: "ButtonRole", host: "Role", swift: "ButtonRole", doc: "What a button means.", tags: [{ tag: "Destructive", word: "destructive", swift: "destructive", spelling: Bare }], absent: DefaultSendsNothing }

role_argument : Resolve.Argument
role_argument = { label: "role", field: "role", value: Value(role_union) }

button : Resolve.Element
button = {
	swift: "Button(_:role:action:)",
	tag: "ui-button",
	builder: "button",
	props: "ButtonProps",
	doc: "A button's looks and what it means.",
	builder_doc: "A button titled `title`: a tap sends `msg`.",
	fields: [
		Param({ field: "role", attr: "Role", value: Value(role_union), default: "Default" }),
		Ours({ field: "enabled", roc: "Bool", default: "Bool.True", attrs: "[(Enabled, Ui.bool_word(p.enabled))]" }),
		Ours({ field: "test_id", roc: "Ui.TestId", default: "Untested", attrs: "Ui.test_attrs(p.test_id)" }),
	],
	host_fields: [
		OursHost({ field: "enabled", swift: "Enabled", parse: "read.word(\"enabled\")", doc: "Whether it can be tapped." }),
		FromParam({ field: "role", attr: "Role", value: Value(role_union), doc: "What it means." }),
		OursHost({ field: "testID", swift: "TestID", parse: "read.testID()", doc: "The name UI tests find it by." }),
	],
	arguments: [],
	method: "button",
	main: { swift: "Button(_:role:action:)", view: "Button", params: [Title("title"), Field(role_argument), Action({ label: "action", type: "@MainActor () -> Void" })] },
	shows: Titled({ also: [{ swift: "Button(role:action:label:)", view: "Button", params: [Field(role_argument), Action({ label: "action", type: "@MainActor () -> Void" }), Builder({ label: "label", generic: "Label" })] }] }),
	tells: Sends({ label: "action", type: "@MainActor () -> Void", route: "tap" }),
}

expect
	EmitRoc.elements([button])
		==
		\\import tree.Tree
		\\import Ui
		\\import Values
		\\
		\\Elements := [].{
		\\	## A button's looks and what it means. (SwiftUI's `Button(_:role:action:)`.)
		\\	ButtonProps := {
		\\		role : Values.ButtonRole ?? Default,
		\\		enabled : Bool ?? Bool.True,
		\\		test_id : Ui.TestId ?? Untested,
		\\	}
		\\
		\\	## The attributes `button` sends.
		\\	button_attrs : Elements.ButtonProps -> List(Ui.Attr)
		\\	button_attrs = |p|
		\\		Ui.sent(Role, Values.button_role_word(p.role))
		\\			.concat([(Enabled, Ui.bool_word(p.enabled))])
		\\			.concat(Ui.test_attrs(p.test_id))
		\\
		\\	## A button titled `title`: a tap sends `msg`.
		\\	button : Str, Elements.ButtonProps, msg -> Tree.Node(msg)
		\\	button = |title, props, msg| Tree.hearing("ui-button", Ui.tree_attrs(Elements.button_attrs(props)), [Tree.tap("action", msg)], [Text(title)])
		\\
		\\	## As `button`, but its `action` sends no message.
		\\	button_inert : Str, Elements.ButtonProps -> Tree.Node(msg)
		\\	button_inert = |title, props| Tree.hearing("ui-button", Ui.tree_attrs(Elements.button_attrs(props)), [Tree.inert("action")], [Text(title)])
		\\}
		\\

# Children and a closure (a row's shape): props, then the message, then the kids.
expect
	builder({ ..hstack, tells: Sends({ label: "action", type: "@MainActor () -> Void", route: "select" }) })
		.contains("\thstack : Elements.HStackProps, msg, List(Tree.Node(msg)) -> Tree.Node(msg)\n\thstack = |props, msg, kids| Tree.hearing(\"ui-hstack\", Ui.tree_attrs(Elements.hstack_attrs(props)), [Tree.tap(\"action\", msg)], kids)\n")

# Bare and silent: props only, and no children.
expect
	builder({ ..hstack, shows: Bare })
		.contains("\thstack : Elements.HStackProps -> Tree.Node(msg)\n\thstack = |props| Tree.element(\"ui-hstack\", Ui.tree_attrs(Elements.hstack_attrs(props)), [])\n")

# Rule 15: whole points at least one, made only by `from_points`, sent as the bare digits.
expect
	modifier(kerning)
		==
		[
			\\	## How far apart. Only `Kerning.from_points` makes one, so none is below 1. (SwiftUI's
			\\	## `Text.kerning(_:)`, sent as `kerning`: whole points, at least 1.)
			\\	Kerning :: { points : U32 }.{
			\\		is_eq : _
			\\
			\\		## `points`, if at least 1.
			\\		from_points : U32 -> Try(Values.Kerning, [BelowLeast])
			\\		from_points = |points|
			\\			if points >= 1 {
			\\				Ok({ points: points })
			\\			} else {
			\\				Err(BelowLeast)
			\\			}
			\\
			\\		## The points.
			\\		to_points : Values.Kerning -> U32
			\\		to_points = |held| held.points
			\\	}
			\\
			\\	kerning_word : Values.Kerning -> Str
			\\	kerning_word = |value| value.to_points().to_str()
			\\
		]
