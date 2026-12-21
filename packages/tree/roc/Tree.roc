## A screen as plain data, generic in its message (`msg`: each page's own, so a page's tree can
## hold no other page's message). An element has a tag, a key among its siblings, attributes as
## name and value, the events it hears and its children; a list of rows is keyed whole or not at
## all (`Tree.keyed`). A node that hears an event carries the event's name and its handler in a
## box: the host learns only which events a node hears, and hands a tap back to Roc by the node's
## path (`Tree.dispatch`), never opening the box. Which tags and attributes mean what is the
## host's vocabulary, not this module's (a vocabulary's own package, such as `packages/ui`, finds
## elements by its attributes).
##
## What the host is sent is patches, in the format the C diff (TreeDiff.c) writes and Roc's own
## writes the same (`Tree.mount`, `Tree.diff`; a host's tests hold the two against each other):
## - each op is `kind:u8 depth:u8 path:u16[depth]`, then its payload; a path counts children
##   from the tree's root, as the tree stands when the op is applied (ops apply in order);
## - 1 Mount(subtree): the whole tree, at the empty path; 2 Insert(subtree): a new child at the
##   path; 3 Remove: the child at the path; 4 Replace(subtree): the node at the path, anew;
##   5 SetAttr(name, value); 6 RemoveAttr(name); 7 SetText(text): a text node's words;
##   8 SetListens(count:u32, events): the events the element hears;
## - a subtree is written root first: an element is `0`, its tag, its key, `count:u32` and each
##   attribute's name and value, `count:u32` and each event, `count:u32` and each child; a text
##   is `1` and its words; a text is `length:u32` and its UTF-8 bytes; integers little-endian.

Tree := [].{

	## An element (its tag, its key among its siblings, its attributes, the events it hears,
	## its children) or a text.
	Node(msg) := [Element({ tag : Str, key : Str, attrs : List(Tree.Attr), on : List(Tree.Listen(msg)), kids : List(Tree.Node(msg)) }), Text(Str)]

	## An attribute as the host reads it: its name and its value.
	Attr : (Str, Str)

	## An event the node hears, and its handler, boxed (in a record: the glue takes a box of a
	## tag union for a recursive union's own box): the host never opens it.
	Listen(msg) := { event : Str, handler : Box({ run : Tree.Handler(msg) }) }

	## A tap's message, or a text field's (the message made of what was typed), or nothing: a
	## control that hears a tap and does nothing with it.
	Handler(msg) := [Tap(msg), Typed(Str -> msg), Inert]

	## An element with no key that hears nothing.
	element : Str, List(Tree.Attr), List(Tree.Node(msg)) -> Tree.Node(msg)
	element = |tag, attrs, kids| Element({ tag, key: "", attrs, on: [], kids })

	## An element with no key that hears `on`.
	hearing : Str, List(Tree.Attr), List(Tree.Listen(msg)), List(Tree.Node(msg)) -> Tree.Node(msg)
	hearing = |tag, attrs, on, kids| Element({ tag, key: "", attrs, on, kids })

	## A tap's handler for `event`.
	tap : Str, msg -> Tree.Listen(msg)
	tap = |event, msg| { event, handler: Box.box({ run: Tap(msg) }) }

	## A text field's handler for `event`: the message made of what was typed.
	typed : Str, (Str -> msg) -> Tree.Listen(msg)
	typed = |event, made| { event, handler: Box.box({ run: Typed(made) }) }

	## A handler for `event` that does nothing with it (a control that hears a tap and ignores it).
	inert : Str -> Tree.Listen(msg)
	inert = |event| { event, handler: Box.box({ run: Inert }) }

	## Each of `items` drawn by `drawn`, keyed by `key`: a list is keyed whole or not at all.
	keyed : List(a), (a -> Str), (a -> Tree.Node(msg)) -> List(Tree.Node(msg))
	keyed = |items, key, drawn| items.map(|item| keyed_as(key(item), drawn(item)))

	## `node` keyed by `key` among its siblings, alone (a row that is there or not, whose
	## neighbours would otherwise be taken for it).
	keyed_one : Str, Tree.Node(msg) -> Tree.Node(msg)
	keyed_one = |key, node| keyed_as(key, node)

	## The patches that make `old` into `new` (Roc's own diff, for a host without the C diff and
	## for tests that hold the C diff's bytes against it): the C diff's ops, in its order, found by
	## comparing contents (Roc cannot see addresses).
	diff : Tree.Node(msg), Tree.Node(msg) -> List(U8)
	diff = |old, new| if (same_kind(old, new)) compared(List.with_capacity(1024), [], old, new) else written([4, 0], new)

	## `node` with its handlers' messages left out: the same elements, attributes, texts and
	## events heard, every handler `Inert`. What a host's tests read of a page's tree when they
	## take any page's (their trees hear different messages); never drawn.
	unheard : Tree.Node(msg) -> Tree.Node(other)
	unheard = |node|
		match node {
			Text(words) => Text(words)
			Element({ tag, key, attrs, on, kids }) => Element({ tag, key, attrs, on: on.map(|listen| Tree.inert(listen.event)), kids: kids.map(Tree.unheard) })
		}

	## The patches that mount `node` whole: one Mount op at the empty path.
	mount : Tree.Node(msg) -> List(U8)
	mount = |node| written(List.with_capacity(4096).concat([1, 0]), node)

	## The message of the handler for `event` of the node at `path` in `tree`, given the event's
	## `payload` (a text field's text); `Ignored` when no node is at the path (the host refuses a
	## replaced node by its life; this is the same refusal a level down), it does not hear the
	## event, or its handler does nothing.
	dispatch : Tree.Node(msg), List(U16), Str, List(U8) -> [Ignored, Msg(msg)]
	dispatch = |tree, path, heard, payload|
		match node_at(tree, path) {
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
node_at : Tree.Node(msg), List(U16) -> Try(Tree.Node(msg), [NoNode])
node_at = |node, path|
	match path {
		[] => Ok(node)
		[first, .. as rest] =>
			match node {
				Element({ kids, .. }) =>
					match kids.get(first.to_u64()) {
						Ok(kid) => node_at(kid, rest)
						Err(_) => Err(NoNode)
					}
				Text(_) => Err(NoNode)
			}
	}

## `node` keyed by `key`.
keyed_as : Str, Tree.Node(msg) -> Tree.Node(msg)
keyed_as = |key, node|
	match node {
		Element({ tag, attrs, on, kids, .. }) => Element({ tag, key, attrs, on, kids })
		Text(words) => Text(words)
	}

## `out` with `node` written after it, root first.
written : List(U8), Tree.Node(msg) -> List(U8)
written = |out, node|
	match node {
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

# ── Roc's own diff (where there is no C diff): the C diff's ops, in its order, by contents ───

## `node` and its path's op head: the op `kind` at `path`.
op_at : List(U8), U8, List(U16) -> List(U8)
op_at = |out, kind, path| path.fold(out.concat([kind, path.len().to_u8_wrap()]), |so_far, step| so_far.concat([step.to_u8_wrap(), step.shr_wrap(8).to_u8_wrap()]))

## Whether two nodes are the same node in their lists: both texts, or elements of one tag and key.
same_kind : Tree.Node(msg), Tree.Node(msg) -> Bool
same_kind = |a, b|
	match (a, b) {
		(Text(_), Text(_)) => Bool.True
		(Element(x), Element(y)) => x.tag == y.tag and x.key == y.key
		(Text(_), Element(_)) | (Element(_), Text(_)) => Bool.False
	}

## The ops that make `a` into `b` (the same node in its list), at `path`.
compared : List(U8), List(U16), Tree.Node(msg), Tree.Node(msg) -> List(U8)
compared = |out, path, a, b|
	match (a, b) {
		(Text(x), Text(y)) => if (x == y) out else with_text(op_at(out, 7, path), y)
		(Element(x), Element(y)) => {
			attributed = compared_attrs(out, path, x.attrs, y.attrs)
			heard = compared_listens(attributed, path, x.on, y.on)
			compared_kids(heard, path, x.kids, y.kids)
		}
		(Text(_), Element(_)) | (Element(_), Text(_)) => crash "internal: compared nodes of different kinds"
	}

compared_attrs : List(U8), List(U16), List(Tree.Attr), List(Tree.Attr) -> List(U8)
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

compared_listens : List(U8), List(U16), List(Tree.Listen(msg)), List(Tree.Listen(msg)) -> List(U8)
compared_listens = |out, path, x, y| {
	events = y.map(|l| l.event)
	if x.map(|l| l.event) == events {
		out
	} else {
		events.fold(counted(op_at(out, 8, path), events.len()), with_text)
	}
}

compared_kids : List(U8), List(U16), List(Tree.Node(msg)), List(Tree.Node(msg)) -> List(U8)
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
	$out = middled($out, path, $p, xs.sublist({ start: $p, len: n - $p - $q }), ys.sublist({ start: $p, len: m - $p - $q }))
	var $k = $p
	while $k > 0 {
		$k = $k - 1
		$out = compared($out, path.append($k.to_u16_wrap()), at_index(xs, $k), at_index(ys, $k))
	}
	$out
}

## The node at `i` of `nodes`, which holds it.
at_index : List(Tree.Node(msg)), U64 -> Tree.Node(msg)
at_index = |nodes, i| nodes.get(i) ?? crash "internal: a child index past its list"

## Whether a list's nodes are all different nodes.
distinct : List(Tree.Node(msg)) -> Bool
distinct = |nodes|
	nodes.map_with_index(|node, i| (node, i)).all(|(node, i)| !nodes.drop_first(i + 1).any(|other| same_kind(node, other)))

## Where a node like `like` is in `nodes`.
index_like : List(Tree.Node(msg)), Tree.Node(msg) -> [Found(U64), Absent]
index_like = |nodes, like|
	match nodes.find_first_index(|node| same_kind(node, like)) {
		Ok(i) => Found(i)
		Err(_) => Absent
	}

## The ops for the children between the common prefix and suffix, `a` (old) and `b` (new),
## both from index `p`, as the C diff writes them.
middled : List(U8), List(U16), U64, List(Tree.Node(msg)), List(Tree.Node(msg)) -> List(U8)
middled = |out, path, p, a, b| {
	n = a.len()
	m = b.len()
	at = |i| path.append((p + i).to_u16_wrap())
	removed = |so_far, i| op_at(so_far, 3, at(i))
	inserted = |so_far, j, node| written(op_at(so_far, 2, at(j)), node)
	if distinct(a) and distinct(b) {
		found = b.map(|node| index_like(a, node))
		kept = found.join_map(
			|f|
				match f {
					Found(i) => [i]
					Absent => []
				},
		)
		ordered = kept.map_with_index(|i, k| (i, k)).all(|(i, k)| k == 0 or (kept.get(k - 1) ?? 0) < i)
		if !ordered {
			gone = downfrom(0, n).fold(out, removed)
			b.map_with_index(|node, j| (node, j)).fold(gone, |so_far, (node, j)| inserted(so_far, j, node))
		} else {
			gone = downfrom(0, n).fold(
				out,
				|so_far, i|
					match index_like(b, at_index(a, i)) {
						Found(_) => so_far
						Absent => removed(so_far, i)
					},
			)
			b.map_with_index(|node, j| (node, j)).fold(
				gone,
				|so_far, (node, j)|
					match index_like(a, node) {
						Found(i) => compared(so_far, at(j), at_index(a, i), node)
						Absent => inserted(so_far, j, node)
					},
			)
		}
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
