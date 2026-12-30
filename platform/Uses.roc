## One empty call to the host per native service, for the build to see: an app's archive asks the
## linker for the calls of the services it can reach, and for no others (`Service`).
Uses := [].{
	address_book! : () => {}
	settings! : () => {}
	file_import! : () => {}
	storage! : () => {}
	dates! : () => {}
	notifications! : () => {}
	http! : () => {}
}
