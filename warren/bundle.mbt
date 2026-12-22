///|
// Reject links before copying: following a directory link can recurse forever
// or accidentally embed files outside public/.
#cfg(target="native")
async fn validate_bundle_tree(dir : SourcePath) -> Unit {
  for
    name in @fs.readdir(
      source_path_to_string(dir),
      include_hidden=true,
      sort=true,
    ) {
    let path = dir.join(name)
    match @fs.kind(source_path_to_string(path), follow_symlink=false) {
      Regular => ()
      Directory => validate_bundle_tree(path)
      _ => fail("Bundle inputs must be regular files or directories: `\{path}`")
    }
  }
}

///|
#cfg(target="native")
async fn bundle_server(
  root : SourcePath,
  entry : SourcePath,
  assets : SourcePath,
  temp : SourcePath,
) -> SourcePath {
  let dir = source_path_to_string(assets)
  let extra_env : Map[String, String] = Map([])
  if @async.platform is MacOS {
    let zip = source_path_to_string(temp.join("assets.zip"))
    @bundle.write_zip(dir, zip)
    // MOON_CC_WRAPPER only sees compilation. Use a build-local compiler
    // driver so the linker receives the section without editing moon.pkg.
    let driver = source_path_to_string(temp.join("cc"))
    let script =
      #|#!/bin/sh
      #|link=no
      #|for arg do
      #|  case "$arg" in
      #|    -c|-E|-S|-dynamiclib|-shared|-bundle) exec "$WARREN_CC" "$@" ;;
      #|    -o) link=yes ;;
      #|  esac
      #|done
      #|if [ "$link" = yes ]; then
      #|  set -- "$@" -Xlinker -sectcreate -Xlinker __BUNDLE -Xlinker __assets -Xlinker "$WARREN_ZIP"
      #|fi
      #|exec "$WARREN_CC" "$@"
    @fs.write_file(
      driver,
      script,
      create_mode=CreateOrTruncate,
      permission=0o700,
    )
    extra_env["MOON_CC"] = driver
    extra_env["WARREN_CC"] = @env.get_env_var("MOON_CC").unwrap_or("cc")
    extra_env["WARREN_ZIP"] = zip
  }
  let artifact = run_build_only(
    root,
    entry,
    "native",
    true,
    target_dir=temp.join("build"),
    extra_env~,
  )
  let executable = source_path_to_string(artifact)
  if @async.platform is MacOS {
    guard @bundle.open(executable) is Some(files) else {
      fail("The native linker did not embed the asset bundle.")
    }
    files.close()
    return artifact
  }
  let packed = temp.join(Path::basename(executable).to_owned())
  @bundle.pack_dir(executable, dir, source_path_to_string(packed))
  packed
}

///|
#cfg(target="wasm")
#warnings("-unused_async")
async fn build_bundle(
  _layout : ProjectLayout,
  _target : ServerTarget,
  _dist : SourcePath,
) -> Unit {
  fail("--bundle requires a native build of Warren.")
}

///|
#cfg(target="native")
async fn build_bundle(
  layout : ProjectLayout,
  target : ServerTarget,
  dist : SourcePath,
) -> Unit {
  guard target is Native else {
    fail("--bundle requires --server-target native.")
  }
  if layout.public_dir is Some(dir) {
    validate_bundle_tree(dir)
  }
  let temp_string = @fs.tmpdir(prefix="warren-bundle")
  defer @fs.rmdir(temp_string, recursive=true)
  let temp = SourcePath::new(temp_string)
  let browser = run_build_only(layout.root, layout.browser_entry, "js", true)
  let assets = temp.join("static")
  assemble_static(layout.public_dir, browser, assets, true)
  let entry = match layout.server_entry {
    Some(entry) => entry
    None => {
      let entry = temp.join("server.mbtx")
      @fs.write_file(
        source_path_to_string(entry),
        bundle_server_source,
        create_mode=CreateOrTruncate,
        permission=0o600,
      )
      entry
    }
  }
  let artifact = bundle_server(layout.root, entry, assets, temp)
  ensure_clean_dir(dist)
  ignore(copy_server_artifact(artifact, dist, Native))
  log("build", "Bundled executable written to \{dist}")
}
