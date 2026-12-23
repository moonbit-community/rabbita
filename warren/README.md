# warren

`warren` previews and builds browser-only or full-stack MoonBit applications.

## Install

```sh
moon install moonbit-community/warren
```

## Project entries

Warren uses package directories as entries and does not inspect `moon.mod`,
`moon.pkg`, or `moon.work` contents:

- `cmd/browser` is the default browser entry and is always built for `js`.
- `cmd/server` is the optional server entry and is built for `wasm` by default,
  or `native` with `--server-target native`.

Override either convention when needed:

```sh
warren dev --browser-entry frontend --server-entry backend
warren build --browser-entry frontend --server-entry backend
```

Standalone `.mbtx` files can also be used as browser entries:

```sh
warren dev page.mbtx
warren build page.mbtx
```

Pass an empty server entry to ignore an existing `cmd/server` and select the
browser-only workflow. The browser entry cannot be empty.

```sh
warren dev --server-entry ""
warren build --server-entry ""
```

The browser entry is required. If no server entry exists, `warren dev` starts
the built-in development server with its diagnostics, live reload, and optional
`--direct` mode. If a server entry exists, Warren starts that program instead,
sets `WARREN_DIST` to the absolute static directory and `WARREN_PORT` to the
selected port, and leaves HTTP/static serving to the program. In `warren dev`,
`--direct` implies `--server-entry ""` and therefore uses the built-in server.
Warren also sets `WARREN_CLIENT` to an external reload script served by its
development hub. Rabbita SSR applications can inject this script through
`moonbit-community/rabbita/server/plugin`, without depending on a particular
HTTP server library. `WARREN_MODE` is set to `DEV`.
Successful browser rebuilds replace the assets in `WARREN_DIST` and reload
connected pages without modifying `index.js` or restarting an unchanged server.

Use `-C` (or `--directory`) with every subcommand to choose the project root:

```sh
warren -C path/to/project dev
warren build -C path/to/project
warren -C path/to/parent new my-app
```

Entry, public, and output paths must stay inside that project root. Build output
must be a safe child directory and cannot overlap an entry or the public
directory. The minimized template's root browser entry is the one exception:
its `dist/` child is safe because Warren deletes only that child.

## Development

```sh
warren dev
warren dev --public-dir shared/public --port 4301
warren dev --server-target native
```

`public/` is used automatically when it exists. Warren watches the whole
project root and ignores `.git`, `_build`, `.mooncakes`, every directory named
`dist`, and its own temporary build directory.

Browser-only build failures are reported in the development UI while the last
successful static output remains available. In full-stack mode, a build failure
stops the server and exits Warren. A native server is restarted only when its
artifact changes or the previous process has exited.

## Release build

```sh
warren build
warren build --public-dir shared/public --dist output
warren build --server-target native
```

The default output directory is `dist/`. Warren clears it at the start, copies
public files, writes the browser artifact as `index.js`, creates or updates
`index.html`, and copies an optional server artifact under its original
basename. Browser and server builds run serially in release mode, reuse Moon's
default build cache, and locate artifacts only from the `--build-only` JSON
result without inspecting `_build`. After a wasm server build, Warren prints the
command for starting the copied artifact, for example:

```sh
cd /absolute/path/to/dist && moon run server.wasm
```

## Single-executable bundles

```sh
warren build --bundle
warren build page.mbtx --bundle
warren build --bundle --browser-entry main --dist output
```

`--bundle` selects a native release build. An explicit `--server-target wasm`
is rejected. The build embeds the final `index.js`, `index.html`, and every
file in `public/`, including nested and hidden files, CSS, images, and fonts.
Only the executable is placed in `dist/`; it can serve these resources from
any working directory without Warren, Moon, or a separate static directory.
This packages static resources, not external libraries or other runtime data
used by application code. Native executables target the build machine's OS
and architecture.

Use a native build of Warren for `--bundle`. Warren packages the files as a
ZIP with `moonbit-community/bundle`. On Windows and Linux it appends the ZIP
to the unsigned executable. On macOS it links the ZIP into a single-architecture
Mach-O executable. Sign the final executable after bundling. Symlinks and
special files in public assets are rejected.

For a browser-only project (including `.mbtx`), Warren generates a small
static HTTP server using MoonBack's `from_reader()` middleware.
It defaults to `127.0.0.1:4300`; use `WARREN_HOST` and `WARREN_PORT` to configure
it at runtime. It supports GET/HEAD, MIME types, and directory `index.html`
pages. Unknown paths return 404; there is no automatic SPA history fallback.

### New projects with a server

```sh
warren new my-app --template server
cd my-app
warren dev --server-target native
warren build --bundle
```

The server template includes `cmd/browser`, a Moonback server in `cmd/server`,
and `public/`. It reads bundled files on demand and uses files on disk
for development and ordinary builds.

### Migrating existing server entries

Remove `warren_assets.mbt` and calls to `warren_assets()`. Run
`moon add moonbit-community/bundle@0.1.0` and import `moonbit-community/bundle`
in the native server package. Open the archive once and keep it open until
all requests finish. If `open_self()` returns `None`, use the existing disk
or development handler.

```moonbit
if @bundle.open_self() is Some(files) {
  defer files.close()
  let server = @rabbita_server.Server(
    api~,
    port=3000,
    assets=path => files.read(path),
    component?,
  )
  defer server.close()
  server.run_forever()
}
```

`examples/document/cmd/server` demonstrates this integration:

```sh
warren -C examples/document build --browser-entry main --bundle
```

In Rabbita 0.20.0, `Server(assets=...)` takes an asynchronous reader instead of a map.
In production the reader replaces `dist`; in development Warren's live files
are used. An SSR `component` still owns `/`. Missing resources fall through
to application routes.

For MoonBack, upgrade to `moonbitlang/moonback@0.10.0` or later and import
`moonbitlang/moonback/middlewares/unstable_static` as `@static`. Use
`@static.from_reader(path => files.read(path), rewrite_trailing_slash_index=true)`.
The reader receives
decoded relative paths such as `index.js`, not URLs such as `/index.js`.

### macOS server manifest

For a custom server, copy its `moon.pkg` to `moon.pkg.in` and add the following
link configuration to the copy. Keep imports and shared settings in sync.
Warren replaces the unquoted placeholder with a quoted string.

```moonbit
options(
  link: { "native": { "cc-link-flags": @WARREN_LINK_FLAGS@ } },
)
```

Only `warren build --bundle` on macOS uses this template. It temporarily
replaces `moon.pkg` while linking, then restores the original. Avoid concurrent
builds or edits in that package. If the process is forcibly killed, restore
`moon.pkg.warren-backup` to `moon.pkg` before building again. Browser-only
projects use a temporary server package and need no template.

## New project

For a frontend and Moonback server with bundle support already configured:

```sh
warren new my-app --template server
cd my-app
warren dev --server-target native
```

The `default` browser-only template uses an explicit `main` entry:

```sh
warren new my-app
cd my-app
warren dev --browser-entry main
```

For the minimized root-package template:

```sh
warren new tiny-app --template minimized
cd tiny-app
warren dev --browser-entry .
```

## Help

```sh
warren --help
warren new --help
warren dev --help
warren build --help
```
