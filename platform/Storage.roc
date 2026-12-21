## What an app keeps between launches: bytes under a name, in the app's own files on the phone
## (its Application Support, which iOS backs up, and deletes with the app). It asks nothing of the
## person. A save replaces what was under the name whole or not at all, and the host does the saves
## and loads one at a time in the order the app asked, so a load after a save reads it, and an
## older save never lands over a newer one. Any `Str` is a name; two that differ are two places.
Storage := [].{

	## What came of a load: nothing was ever saved under the name; what was saved last; or something
	## is there and could not be read, with why. Saving over an `Unreadable` replaces what may yet be
	## read another time.
	Loaded := [NothingSaved, Loaded(List(U8)), Unreadable(Str)].{
		is_eq : _
	}

	## What came of a save: kept, or not, with why (the phone is full, say); then what was saved
	## before is still there.
	Saved := [Saved, Unsaved(Str)].{
		is_eq : _
	}
}
