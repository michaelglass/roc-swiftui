## A screen as plain data, generic in its message (`msg`: each page's own, so a page's view can
## hold no other page's message). An element has a tag, a key among its siblings, attributes as
## name and value, the events it hears and its children; a list of rows is keyed whole or not at
## all (`View.keyed`). A node that hears an event carries the event's name and its handler in a
## box: the host learns only which events a node hears, and hands a tap back to Roc by the node's
## path (`View.dispatch`), never opening the box. Which tags and attributes mean what is the
## host's vocabulary, not this module's (a vocabulary's own package, such as `packages/ui`, finds
## elements by its attributes).
##
## What the host is sent is patches, in the format the C diff (ViewDiff.c) writes and Roc's own
## writes the same (`View.mount`, `View.diff`; a host's tests hold the two against each other):
## - each op is `kind:u8 depth:u8 path:u16[depth]`, then its payload; a path counts children
##   from the view's root, as the view stands when the op is applied (ops apply in order);
## - 1 Mount(subtree): the whole view, at the empty path; 2 Insert(subtree): a new child at the
##   path; 3 Remove: the child at the path; 4 Replace(subtree): the node at the path, anew;
##   5 SetAttr(name, value); 6 RemoveAttr(name); 7 SetText(text): a text node's words;
##   8 SetListens(count:u32, events): the events the element hears;
##   9 Order(count:u32, from:u16[count]): the `count` children from the path's on, in a new order,
##   each given by where it was, counted from the path's;
## - a subtree is written root first: an element is `0`, its tag, its key, `count:u32` and each
##   attribute's name and value, `count:u32` and each event, `count:u32` and each child; a text
##   is `1` and its words; a text is `length:u32` and its UTF-8 bytes; integers little-endian.

## An element (its tag, its key among its siblings, its attributes, the events it hears,
## its children), a text, or a part drawn only when what it is drawn from has moved (`View.lazy`).
View(msg) := [Element({ tag : Str, key : Str, attrs : List(View.Attr), on : List(View.Listen(msg)), kids : List(View(msg)) }), Text(Str), Lazy(View.Part(msg))].{

	## An attribute as the host reads it: its name and its value.
	Attr : (Str, Str)

	## An event the node hears, and its handler, boxed (in a record: the glue takes a box of a
	## tag union for a recursive union's own box): the host never opens it.
	Listen(msg) := { event : Str, handler : Box({ run : View.Handler(msg) }) }

	## A tap's message, or a text field's (the message made of what was typed), or nothing: a
	## control that hears a tap and does nothing with it.
	Handler(msg) := [Tap(msg), Typed(Str -> msg), Inert]

	## An element with no key that hears nothing.
	element : Str, List(View.Attr), List(View(msg)) -> View(msg)
	element = |tag, attrs, kids| Element({ tag, key: "", attrs, on: [], kids })

	## An element with no key that hears `on`.
	hearing : Str, List(View.Attr), List(View.Listen(msg)), List(View(msg)) -> View(msg)
	hearing = |tag, attrs, on, kids| Element({ tag, key: "", attrs, on, kids })

	## A tap's handler for `event`.
	tap : Str, msg -> View.Listen(msg)
	tap = |event, msg| { event, handler: Box.box({ run: Tap(msg) }) }

	## A text field's handler for `event`: the message made of what was typed.
	typed : Str, (Str -> msg) -> View.Listen(msg)
	typed = |event, made| { event, handler: Box.box({ run: Typed(made) }) }

	## A handler for `event` that does nothing with it (a control that hears a tap and ignores it).
	inert : Str -> View.Listen(msg)
	inert = |event| { event, handler: Box.box({ run: Inert }) }

	## A part of a view that `lazy` made: its key among its siblings, how to draw it (boxed: the host compares
	## the memory of two and never calls one), and what it last drew.
	Part(msg) := { key : Str, draw : View.PartDraw(msg), last : [Undrawn, Drew({ number : U64, view : Box(View(msg)) })] }

	## What draws a lazy part.
	PartDraw(msg) : Box({ run : {} -> View(msg) })

	## `drawn(data)`, drawn again only once `data` has moved; until then it is neither drawn nor
	## compared. `data` is what the model holds (`model.rows`), not a value made in `view`, which is in new
	## memory every turn and so always drawn. For the same reason `drawn` is a named function, or a
	## lambda that uses nothing but what it is given.
	lazy : (data -> View(msg)), data -> View(msg)
	lazy = |drawn, data| Lazy({ key: "", draw: Box.box({ run: |{}| drawn(data) }), last: Undrawn })

	## A node as it shows.
	Look(msg) : [Element({ tag : Str, key : Str, attrs : List(View.Attr), on : List(View.Listen(msg)), kids : List(View(msg)) }), Text(Str)]

	## `node` as it shows: a lazy part is what it draws.
	look : View(msg) -> View.Look(msg)
	look = |node|
		match node {
			Element(held) => Element(held)
			Text(words) => Text(words)
			Lazy({ key, draw, last }) => {
				inner =
					match last {
						Drew({ view, .. }) => Box.unbox(view)
						Undrawn => (Box.unbox(draw).run)({})
					}
				View.look(if (key == "") inner else keyed_as(key, inner))
			}
		}

	## `node` with every lazy part drawn, and none left lazy: for a host with a diff of its own.
	whole : View(msg) -> View(msg)
	whole = |node|
		match View.look(node) {
			Text(words) => Text(words)
			Element({ tag, key, attrs, on, kids }) => Element({ tag, key, attrs, on, kids: kids.map(View.whole) })
		}

	## Whether what two lazy parts are drawn from is the same memory, as the host tells (`Same.memory!`
	## of the platform), handing both back: `KeptAndChecked` asks for the part to be drawn anyway, and to
	## be what it was.
	Compared(msg) : { one : View.PartDraw(msg), other : View.PartDraw(msg), told : [Moved, Kept, KeptAndChecked] }

	## A view on the screen, its lazy parts drawn, each drawing numbered: a part with the number it had
	## is what it was, however the parts around it moved.
	Drawn(msg) :: { view : View(msg), next : U64 }.{

		## The first view, every part drawn.
		first : View(msg) -> View.Drawn(msg)
		first = |view| {
			{ now, next } = drawn_first(view, 0)
			{ view: now ?? view, next }
		}

		## The view after `drawn`, only the lazy parts that moved drawn, and the patches that make it.
		turn! : View.Drawn(msg), View(msg), (View.PartDraw(msg), View.PartDraw(msg) => View.Compared(msg)) => { drawn : View.Drawn(msg), patches : List(U8) }
		turn! = |old, new, compare!| {
			{ now, next } = if (holds_lazy(new)) drawn_again!(old.view, new, old.next, compare!) else { now: Err(AsItWas), next: old.next }
			view = now ?? new
			{ drawn: { view, next }, patches: View.diff(old.view, view) }
		}

		## As `turn!`, for a host that does not compare memory: every lazy part is drawn.
		turn : View.Drawn(msg), View(msg) -> { drawn : View.Drawn(msg), patches : List(U8) }
		turn = |old, new| {
			{ now, next } = drawn_first(new, old.next)
			view = now ?? new
			{ drawn: { view, next }, patches: View.diff(old.view, view) }
		}

		## How many times a lazy part has been drawn, for tests to count.
		drawings : View.Drawn(msg) -> U64
		drawings = |drawn| drawn.next

		## The patches that mount it whole.
		mounted : View.Drawn(msg) -> List(U8)
		mounted = |drawn| View.mount(drawn.view)

		## As `View.dispatch`, on the view on the screen.
		heard : View.Drawn(msg), List(U16), Str, List(U8) -> [Ignored, Msg(msg)]
		heard = |drawn, path, event, payload| View.dispatch(drawn.view, path, event, payload)
	}

	## Each of `items` drawn by `drawn`, keyed by `key`: a list is keyed whole or not at all.
	keyed : List(a), (a -> Str), (a -> View(msg)) -> List(View(msg))
	keyed = |items, key, drawn| items.map(|item| keyed_as(key(item), drawn(item)))

	## `node` keyed by `key` among its siblings, alone (a row that is there or not, whose
	## neighbours would otherwise be taken for it).
	keyed_one : Str, View(msg) -> View(msg)
	keyed_one = |key, node| keyed_as(key, node)

	## The patches that make `old` into `new` (Roc's own diff, for a host without the C diff and
	## for tests that hold the C diff's bytes against it): the C diff's ops, in its order, found by
	## comparing contents (Roc cannot see addresses).
	diff : View(msg), View(msg) -> List(U8)
	diff = |old, new| if (same_kind(old, new)) compared(List.with_capacity(1024), [], old, new) else written([4, 0], new)

	## `node` with its handlers' messages left out: the same elements, attributes, texts and
	## events heard, every handler `Inert`. What a host's tests read of a page's view when they
	## take any page's (their views hear different messages); never drawn.
	unheard : View(msg) -> View(other)
	unheard = |node|
		match View.look(node) {
			Text(words) => Text(words)
			Element({ tag, key, attrs, on, kids }) => Element({ tag, key, attrs, on: on.map(|listen| View.inert(listen.event)), kids: kids.map(View.unheard) })
		}

	## The patches that mount `node` whole: one Mount op at the empty path.
	mount : View(msg) -> List(U8)
	mount = |node| written(List.with_capacity(4096).concat([1, 0]), node)

	## The message of the handler for `event` of the node at `path` in `view`, given the event's
	## `payload` (a text field's text); `Ignored` when no node is at the path (the host refuses a
	## replaced node by its life; this is the same refusal a level down), it does not hear the
	## event, or its handler does nothing.
	dispatch : View(msg), List(U16), Str, List(U8) -> [Ignored, Msg(msg)]
	dispatch = |view, path, heard, payload|
		match node_at(view, path) {
			Ok(Element({ on, .. })) =>
				match on.find_first(|listen| listen.event == heard) {
					Ok(listen) =>
						match Box.unbox(listen.handler).run {
							Tap(msg) => Msg(msg)
							Typed(made) => Msg(made(Str.from_utf8(payload) ?? crash "contract: a text field sent text that is not UTF-8"))
							Inert => Ignored
						}
					Err(NotFound) => Ignored
				}
			Ok(Text(_)) | Err(NoNode) => Ignored
		}
}

## The node at `path` from `node`.
node_at : View(msg), List(U16) -> Try(View.Look(msg), [NoNode])
node_at = |node, path|
	match path {
		[] => Ok(View.look(node))
		[first, .. as rest] =>
			match View.look(node) {
				Element({ kids, .. }) =>
					match kids.get(first.to_u64()) {
						Ok(kid) => node_at(kid, rest)
						Err(_) => Err(NoNode)
					}
				Text(_) => Err(NoNode)
			}
	}

## `node` keyed by `key`.
keyed_as : Str, View(msg) -> View(msg)
keyed_as = |key, node|
	match node {
		Element({ tag, attrs, on, kids, .. }) => Element({ tag, key, attrs, on, kids })
		Text(words) => Text(words)
		Lazy(part) => Lazy({ key, draw: part.draw, last: part.last })
	}

# ── Lazy parts drawn ────────────────────────────────────────────────────────────────────────

## A node once the lazy parts in it are drawn, `Err(AsItWas)` if it holds none (so a view with none is
## not built again), and the next drawing's number.
Parts(msg) : { now : Try(View(msg), [AsItWas]), next : U64 }

## `node`, every lazy part in it drawn, the first of them numbered `next`.
drawn_first : View(msg), U64 -> Parts(msg)
drawn_first = |node, next|
	match node {
		Text(_) => { now: Err(AsItWas), next }
		Element({ tag, key, attrs, on, kids }) => {
			var $kids = kids
			var $some = Bool.False
			var $next = next
			var $i = 0
			for kid in kids {
				made = drawn_first(kid, $next)
				$next = made.next
				match made.now {
					Ok(view) => {
						$kids = $kids.set($i, view) ?? crash "internal: a child index past its list"
						$some = Bool.True
					}
					Err(AsItWas) => {}
				}
				$i = $i + 1
			}
			{ now: if ($some) Ok(Element({ tag, key, attrs, on, kids: $kids })) else Err(AsItWas), next: $next }
		}
		Lazy({ key, draw, .. }) => {
			inner = (Box.unbox(draw).run)({})
			made = drawn_first(inner, next)
			{ now: Ok(Lazy({ key, draw, last: Drew({ number: made.next, view: Box.box(made.now ?? inner) }) })), next: made.next + 1 }
		}
	}

## `node`, only the lazy parts in it that moved since `old` drawn. Which old part each is held against
## only decides what is saved: a part is drawn unless its own data is the same memory.
drawn_again! : View(msg), View(msg), U64, (View.PartDraw(msg), View.PartDraw(msg) => View.Compared(msg)) => Parts(msg)
drawn_again! = |old, node, next, compare!|
	match node {
		Text(_) => { now: Err(AsItWas), next }
		Element({ tag, key, attrs, on, kids }) => {
			were =
				match View.look(old) {
					Element(held) => held.kids
					Text(_) => []
				}
			var $kids = kids
			var $some = Bool.False
			var $next = next
			var $places = Err(NotMade)
			var $i = 0
			for kid in kids {
				# As a rule a child is where it was, counted from the start or from the end.
				from_end = were.len() + $i
				near =
					match were.get($i) {
						Ok(was) if place_of(was) == place_of(kid) => Ok(was)
						_ =>
							match if (from_end < kids.len()) Err(OutOfBounds) else were.get(from_end - kids.len()) {
								Ok(was) if place_of(was) == place_of(kid) => Ok(was)
								_ => Err(Elsewhere)
							}
					}
				made =
					match near {
						Ok(was) => drawn_again!(was, kid, $next, compare!)
						Err(Elsewhere) =>
							if holds_lazy(kid) {
								found = $places ?? were.fold(Dict.empty(), |so_far, was| so_far.insert(place_of(was), was))
								$places = Ok(found)
								match found.get(place_of(kid)) {
									Ok(was) => drawn_again!(was, kid, $next, compare!)
									Err(_) => drawn_first(kid, $next)
								}
							} else {
								{ now: Err(AsItWas), next: $next }
							}
					}
				$next = made.next
				match made.now {
					Ok(view) => {
						$kids = $kids.set($i, view) ?? crash "internal: a child index past its list"
						$some = Bool.True
					}
					Err(AsItWas) => {}
				}
				$i = $i + 1
			}
			{ now: if ($some) Ok(Element({ tag, key, attrs, on, kids: $kids })) else Err(AsItWas), next: $next }
		}
		Lazy({ key, draw, .. }) =>
			match old {
				Lazy({ draw: old_draw, last: Drew({ number, view }), .. }) => {
					{ one, other, told } = compare!(old_draw, draw)
					kept = Ok(Lazy({ key, draw: one, last: Drew({ number, view }) }))
					match told {
						Kept => { now: kept, next }
						KeptAndChecked =>
							if View.mount((Box.unbox(other).run)({})) == View.mount(Box.unbox(view)) {
								{ now: kept, next }
							} else {
								crash "a lazy part drew something else from the same data"
							}
						Moved => {
							inner = (Box.unbox(other).run)({})
							made = drawn_again!(Box.unbox(view), inner, next, compare!)
							{ now: Ok(Lazy({ key, draw: other, last: Drew({ number: made.next, view: Box.box(made.now ?? inner) }) })), next: made.next + 1 }
						}
					}
				}
				_ => drawn_first(node, next)
			}
	}

## Whether a lazy part is in `node`, or is it.
holds_lazy : View(msg) -> Bool
holds_lazy = |node|
	match node {
		Lazy(_) => Bool.True
		Text(_) => Bool.False
		Element({ kids, .. }) => kids.any(holds_lazy)
	}

## What tells a child from its siblings before a lazy one is drawn.
place_of : View(msg) -> [Words, Named(Str, Str), Part(Str)]
place_of = |node|
	match node {
		Text(_) => Words
		Element({ tag, key, .. }) => Named(tag, key)
		Lazy({ key, .. }) => Part(key)
	}

## `out` with `node` written after it, root first.
written : List(U8), View(msg) -> List(U8)
written = |out, node|
	match View.look(node) {
		Text(words) => with_text(out.append(1), words)
		Element({ tag, key, attrs, on, kids }) => {
			head = counted(with_text(with_text(out.append(0), tag), key), attrs.len())
			named = attrs.fold(head, |so_far, (name, value)| with_text(with_text(so_far, name), value))
			heard = on.fold(counted(named, on.len()), |so_far, listen| with_text(so_far, listen.event))
			kids.fold(counted(heard, kids.len()), written)
		}
	}

## `out` with `text` after it: its length, then its bytes.
with_text : List(U8), Str -> List(U8)
with_text = |out, text| {
	bytes = text.to_utf8()
	counted(out, bytes.len()).concat(bytes)
}

## `out` with `n` after it, as a little-endian u32.
counted : List(U8), U64 -> List(U8)
counted = |out, n| out.concat([n.to_u8_wrap(), n.shr_wrap(8).to_u8_wrap(), n.shr_wrap(16).to_u8_wrap(), n.shr_wrap(24).to_u8_wrap()])

## `out` with `n` after it, as a little-endian u16.
with_u16 : List(U8), U16 -> List(U8)
with_u16 = |out, n| out.concat([n.to_u8_wrap(), n.shr_wrap(8).to_u8_wrap()])

# ── Roc's own diff (where there is no C diff): the C diff's ops, in its order, by contents ───

## `node` and its path's op head: the op `kind` at `path`.
op_at : List(U8), U8, List(U16) -> List(U8)
op_at = |out, kind, path| path.fold(out.concat([kind, path.len().to_u8_wrap()]), with_u16)

## Whether two nodes are the same node in their lists: both texts, or elements of one tag and key.
same_kind : View(msg), View(msg) -> Bool
same_kind = |a, b| name_of(a) == name_of(b)

## The ops that make `a` into `b` (the same node in its list), at `path`.
compared : List(U8), List(U16), View(msg), View(msg) -> List(U8)
compared = |out, path, a, b|
	match (a, b) {
		(Lazy({ last: Drew(x), .. }), Lazy({ last: Drew(y), .. })) if x.number == y.number => out
		_ => compared_looks(out, path, View.look(a), View.look(b))
	}

compared_looks = |out, path, a, b|
	match (a, b) {
		(Text(x), Text(y)) => if (x == y) out else with_text(op_at(out, 7, path), y)
		(Element(x), Element(y)) => {
			attributed = compared_attrs(out, path, x.attrs, y.attrs)
			heard = compared_listens(attributed, path, x.on, y.on)
			compared_kids(heard, path, x.kids, y.kids)
		}
		(Text(_), Element(_)) | (Element(_), Text(_)) => crash "internal: compared nodes of different kinds"
	}

compared_attrs : List(U8), List(U16), List(View.Attr), List(View.Attr) -> List(U8)
compared_attrs = |out, path, x, y|
	if x == y {
		out
	} else {
		lined_up = x.len() == y.len() and x.map(|(name, _)| name) == y.map(|(name, _)| name)
		set =
			y.map_with_index(|attr, i| (attr, i)).fold(
				out,
				|so_far, ((name, value), i)| {
					was = if (lined_up) x.get(i).map_err(|_| NotFound) else x.find_first(|(old, _)| old == name)
					match was {
						Ok((_, old)) if old == value => so_far
						Ok(_) | Err(NotFound) => with_text(with_text(op_at(so_far, 5, path), name), value)
					}
				},
			)
		if lined_up {
			set
		} else {
			x.fold(set, |so_far, (name, _)| if (y.any(|(new, _)| new == name)) so_far else with_text(op_at(so_far, 6, path), name))
		}
	}

compared_listens : List(U8), List(U16), List(View.Listen(msg)), List(View.Listen(msg)) -> List(U8)
compared_listens = |out, path, x, y| {
	events = y.map(|l| l.event)
	if x.map(|l| l.event) == events {
		out
	} else {
		events.fold(counted(op_at(out, 8, path), events.len()), with_text)
	}
}

compared_kids : List(U8), List(U16), List(View(msg)), List(View(msg)) -> List(U8)
compared_kids = |out, path, xs, ys| {
	n = xs.len()
	m = ys.len()
	var $p = 0
	while $p < n and $p < m and same_kind(at_index(xs, $p), at_index(ys, $p)) {
		$p = $p + 1
	}
	var $q = 0
	while $q < n - $p and $q < m - $p and same_kind(at_index(xs, n - 1 - $q), at_index(ys, m - 1 - $q)) {
		$q = $q + 1
	}
	var $out = out
	var $i = 0
	while $i < $q {
		$out = compared($out, path.append((n - 1 - $i).to_u16_wrap()), at_index(xs, n - 1 - $i), at_index(ys, m - 1 - $i))
		$i = $i + 1
	}
	if $p + $q < n or $p + $q < m {
		$out = middled($out, path, $p, xs.sublist({ start: $p, len: n - $p - $q }), ys.sublist({ start: $p, len: m - $p - $q }))
	}
	var $k = $p
	while $k > 0 {
		$k = $k - 1
		$out = compared($out, path.append($k.to_u16_wrap()), at_index(xs, $k), at_index(ys, $k))
	}
	$out
}

## The node at `i` of `nodes`, which holds it.
at_index : List(View(msg)), U64 -> View(msg)
at_index = |nodes, i| nodes.get(i) ?? crash "internal: a child index past its list"

## What tells a node from its siblings: a text is like any other, an element has its tag and key.
name_of : View(msg) -> [Words, Named(Str, Str)]
name_of = |node|
	match View.look(node) {
		Text(_) => Words
		Element({ tag, key, .. }) => Named(tag, key)
	}

## Where each of `nodes` is, by its name: as many as the nodes when they are all different.
places : List(View(msg)) -> Dict([Words, Named(Str, Str)], U64)
places = |nodes| nodes.map_with_index(|node, i| (node, i)).fold(Dict.empty(), |so_far, (node, i)| so_far.insert(name_of(node), i))

## The ops for the children between the common prefix and suffix, `a` (old) and `b` (new),
## both from index `p`, as the C diff writes them.
middled : List(U8), List(U16), U64, List(View(msg)), List(View(msg)) -> List(U8)
middled = |out, path, p, a, b| {
	n = a.len()
	m = b.len()
	at = |i| path.append((p + i).to_u16_wrap())
	removed = |so_far, i| op_at(so_far, 3, at(i))
	inserted = |so_far, j, node| written(op_at(so_far, 2, at(j)), node)
	olds = places(a)
	news = places(b)
	if olds.len() == n and news.len() == m {
		stays = a.map(|node| news.contains(name_of(node)))
		gone = downfrom(0, n).fold(out, |so_far, i| if (stays.get(i) ?? Bool.False) so_far else removed(so_far, i))
		# Where each node that stays is, once the others are gone.
		left = stays.fold(
			{ at: List.with_capacity(n), next: 0 },
			# Taken apart first, so the list's only reference is `at` and it grows in place.
			|{ at: starts, next }, stay| { at: starts.append(next), next: if (stay) next + 1 else next },
		)
		order = b.join_map(
			|node|
				match olds.get(name_of(node)) {
					Ok(i) => [left.at.get(i) ?? 0]
					Err(_) => []
				},
		)
		moved =
			if order.map_with_index(|was, i| was == i).all(|same| same) {
				gone
			} else {
				order.fold(counted(op_at(gone, 9, at(0)), order.len()), |so_far, was| with_u16(so_far, was.to_u16_wrap()))
			}
		b.map_with_index(|node, j| (node, j)).fold(
			moved,
			|so_far, (node, j)|
				match olds.get(name_of(node)) {
					Ok(i) => compared(so_far, at(j), at_index(a, i), node)
					Err(_) => inserted(so_far, j, node)
				},
		)
	} else {
		k = if (n < m) n else m
		paired = upto(0, k).fold(
			out,
			|so_far, i| {
				old = at_index(a, i)
				new = at_index(b, i)
				if (same_kind(old, new)) compared(so_far, at(i), old, new) else written(op_at(so_far, 4, at(i)), new)
			},
		)
		gone = downfrom(k, n).fold(paired, removed)
		upto(k, m).fold(gone, |so_far, j| inserted(so_far, j, at_index(b, j)))
	}
}

## `from`, `from + 1`, … up to `to`, not included.
upto : U64, U64 -> List(U64)
upto = |from, to| if (to <= from) [] else List.repeat({}, to - from).map_with_index(|_, i| from + i)

## `to - 1`, `to - 2`, … down to `from`.
downfrom : U64, U64 -> List(U64)
downfrom = |from, to| if (to <= from) [] else List.repeat({}, to - from).map_with_index(|_, i| to - 1 - i)
