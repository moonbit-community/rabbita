# __WARREN_PROJECT_NAME__

Start the app with live reload:

```sh
warren dev --server-target native
```

Build the frontend and server into `dist/`:

```sh
warren build --server-target native
```

Build a single executable containing the frontend and all `public/` files:

```sh
warren build --bundle
```

Only `warren build --bundle` on macOS temporarily replaces `cmd/server/moon.pkg`
with a copy of `cmd/server/moon.pkg.in`, substituting a quoted MoonBit string
for `@WARREN_LINK_FLAGS@`. Leave the placeholder unquoted. When you change
server imports or other shared settings, update both files.

Run the executable emitted in `dist/`. The server defaults to
`http://127.0.0.1:4300/`; `WARREN_HOST` and `WARREN_PORT` override its address.
The example API is available at `/api/hello`.

Edit `cmd/browser/main.mbt` for the frontend and `cmd/server/main.mbt` for
server routes. The server reads files on demand from the ZIP embedded in the
executable. In development or without a bundle, it serves files from disk.

Direct `moon build --target native` also works. To serve frontend files when
running the server from Moon's build directory, set `WARREN_DIST` to a directory
containing the built frontend. Warren sets this automatically in development.
