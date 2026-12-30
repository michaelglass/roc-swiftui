# shopping

A shopping list on the phone, kept by a server. Both are Roc, each on its own platform, and share a package.

- `shared/`: an item, what the app may ask, and the JSON for both. It is plain Roc, on no platform. If a kind of
  request is added here, the server does not compile until it answers it.
- `phone/`: the app, on this platform.
- `server/`: the server, on [basic-webserver](https://github.com/roc-lang/basic-webserver), with SQLite.

From the repository's root, in two terminals:

1. `scripts/roc.sh platform/examples/shopping/server/main.roc`
2. `scripts/app.sh run platform/examples/shopping/phone`

The server listens only on your Mac, so this works in a simulator, not on a phone.
