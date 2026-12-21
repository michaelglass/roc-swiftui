## A generic named record: the host reads it by value at one instantiation, and holds it boxed
## at another. What is behind a box is never named, so the one named keeps the plain name
## `Labelled` (no instantiation suffix).
Labelled(a) := { label : Str, value : a }
