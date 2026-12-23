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
fn macos_link_flags(zip : SourcePath) -> String {
  "-Xlinker -sectcreate -Xlinker __BUNDLE -Xlinker __assets -Xlinker \{zip.to_string().escape()}"
}

///|
#cfg(target="native")
async fn build_macos_server(
  root : SourcePath,
  entry : SourcePath,
  staged : SourcePath,
) -> SourcePath {
  let manifest = entry.join("moon.pkg").to_string()
  let template = manifest + ".in"
  let backup = manifest + ".warren-backup"
  guard !@fs.exists(backup) else {
    fail(
      "Bundle build in progress or interrupted. Recover `\{manifest}` from `\{backup}` before retrying.",
    )
  }
  guard @fs.exists(template) else {
    fail(
      "macOS --bundle requires `\{template}`. See Warren's server migration instructions.",
    )
  }
  guard @fs.kind(manifest, follow_symlink=false) is Regular &&
    @fs.kind(template, follow_symlink=false) is Regular else {
    fail("Expected regular files at `\{manifest}` and `\{template}`.")
  }
  let config = @fs.read_file(template).text()
  guard config.split_once("@WARREN_LINK_FLAGS@") is Some((before, after)) &&
    !after.contains("@WARREN_LINK_FLAGS@") else {
    fail("Expected exactly one @WARREN_LINK_FLAGS@ in `\{template}`.")
  }
  let cache = root.join("_build/warren").join(entry.relative(root))
  let cached = cache.join("moon.pkg").to_string()
  let zip = cache.join("assets.zip")
  let generated = "\{before}\{macos_link_flags(zip).escape()}\{after}"
  // Preserve the original file, including its permissions, across cancellation.
  @async.protect_from_cancel(() => @fs.rename(manifest, backup, replace=false))
  defer @async.protect_from_cancel(() => {
    @fs.rename(backup, manifest, replace=true)
  })
  // Moon tracks the manifest's mtime, not the ZIP passed to -sectcreate.
  // Only restore that timestamp when both linker inputs are unchanged.
  let compare = ["-s", staged.to_string(), zip.to_string()]
  if @fs.exists(cached) &&
    @fs.kind(cached, follow_symlink=false) is Regular &&
    @fs.read_file(cached).text() == generated &&
    @process.run("/usr/bin/cmp", compare) == 0 {
    @fs.rename(cached, manifest, replace=false)
  } else {
    @fs.remove(cached, allow_missing=true)
    @fs.remove(zip.to_string(), allow_missing=true)
    copy(src=staged, dst=zip)
    @fs.write_file(manifest, generated, create_mode=CreateNew)
  }
  let artifact = run_build_only(root, entry, "native", true)
  @fs.rename(manifest, cached, replace=false)
  artifact
}

///|
#cfg(target="native")
async fn bundle_server(
  layout : ProjectLayout,
  assets : SourcePath,
  temp : SourcePath,
) -> SourcePath {
  let archive = if @async.platform is MacOS {
    let zip = temp.join("assets.zip")
    @bundle.write_zip(assets.to_string(), zip.to_string())
    Some(zip)
  } else {
    None
  }
  let artifact = match (layout.server_entry, archive) {
    (Some(entry), Some(zip)) => build_macos_server(layout.root, entry, zip)
    (Some(entry), None) => run_build_only(layout.root, entry, "native", true)
    (None, _) => {
      let server = temp.join("server")
      create_bundle_server(server, archive.map(macos_link_flags))
      let target_dir = temp.join("build")
      run_build_only(server, server, "native", true, target_dir~)
    }
  }
  let executable = artifact.to_string()
  if @async.platform is MacOS {
    guard @bundle.open(executable) is Some(files) else {
      fail("The native linker did not embed the asset bundle.")
    }
    files.close()
    return artifact
  }
  let packed = temp.join(Path::basename(executable).to_owned())
  @bundle.pack_dir(executable, assets.to_string(), packed.to_string())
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
  let artifact = bundle_server(layout, assets, temp)
  ensure_clean_dir(dist)
  ignore(copy_server_artifact(artifact, dist, Native))
  log("build", "Bundled executable written to \{dist}")
}
