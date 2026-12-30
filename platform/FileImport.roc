## A file brought into the app, two ways. Picked: the app asks (`Effect.import_file`), and the
## person picks one from the Files app's places (iCloud Drive, On My iPhone, a connected server or
## drive; an AirDropped file only once saved to Files) through iOS's document picker. Picking is
## the permission: there is no prompt to answer first and no Info.plist words, so the effect needs
## no value from an earlier answer. Opened: the person opens a file into the app from elsewhere
## (AirDrop, which on an iPhone asks which app opens what it receives; the Share sheet; Files'
## "Open in"), unasked, and the app hears it through `program.opening`. Either way the host reads
## the file inside iOS's security-scoped access and gives it up once read; the app gets the bytes,
## never the file's place.
import Service

FileImport := [].{

	## What came of asking the person for a file: the file picked, its name and every byte; the
	## picker closed with nothing picked; or a file picked that could not be read, with why: over
	## 50 MiB ("too large: …", as its bytes cross in one turn), a package (a .pages or .rtfd
	## document is a folder iOS shows as one file), taken away while it was read, or not downloaded
	## and not reachable. A picker that cannot be shown (no screen free to show it over), or that
	## has not appeared 15 seconds after it was asked for, answers `Unreadable` too.
	Outcome := [Picked({ name : Str, bytes : List(U8) }), Cancelled, Unreadable(Str)].{
		is_eq : _
	}

	## The files an app takes when one is opened into it: none (`Closed`), or those of one type or
	## more (`FileImport.takes`). The app's Info.plist must declare exactly these types (`CFBundleDocumentTypes`'s
	## `LSItemContentTypes`), or iOS would offer it files it does not take, or none it does: the
	## host checks at launch and stops, naming each type that differs. Types are matched as iOS
	## matches them, ignoring case and by conformance (an app taking `public.text` takes a declared
	## `public.vcard`); a document type declared by extension only is refused at launch.
	Opening(msg) := [Closed, Takes(FileImport.Taking(msg))]

	## The files an app takes, made by `FileImport.takes`.
	Taking(msg) :: { needs : Service.Need, type : Str, more : List(Str), opened : FileImport.Opened -> msg }.{

		## The platform only: keeps the service that reads the files in the app.
		use! : FileImport.Taking(msg) => {}
		use! = |taking| Service.use!(taking.needs)

		## The platform only: every type taken.
		types : FileImport.Taking(msg) -> List(Str)
		types = |taking| [taking.type].concat(taking.more)

		## The platform only: a file opened into the app, as the message the app makes of it.
		heard : FileImport.Taking(msg), FileImport.Opened -> msg
		heard = |taking, file| (taking.opened)(file)
	}

	## Files of type `type`, and any of `more` (UTIs, as `public.vcard`), each heard as the message
	## `opened` makes.
	takes : { type : Str, more : List(Str), opened : FileImport.Opened -> msg } -> FileImport.Opening(msg)
	takes = |{ type, more, opened }| Takes({ needs: Needs(Service.file_import), type, more, opened })

	## A file opened into the app: its name and every byte, or why it could not be read (as for a
	## picked file: over 50 MiB, a package, taken away, not reachable).
	Opened := [Received({ name : Str, bytes : List(U8) }), Unreadable(Str)].{
		is_eq : _
	}
}
