## A recursive tag union: each `Tree` in a payload is a box (a heap cell holding a whole
## `Tree`), so the glue allocates and releases one cell per node.
Tree := [Leaf(Str), Node(Tree, Tree)]
