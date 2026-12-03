///|
pub type Path = @p.Path

///|
#derive(Eq, Compare, Hash)
struct SourcePath(String)

///|
pub extend SourcePath with Eq::{equal, not_equal}

///|
pub extend SourcePath with Compare::{compare, op_ge, op_gt, op_le, op_lt}

///|
pub extend SourcePath with Hash::{hash, hash_combine}

///|
pub impl Debug for SourcePath with fn to_repr(self) {
  @debug.Repr::string(self.0)
}

///|
pub extend SourcePath with Debug::{to_repr}

///|
pub fn SourcePath::new(s : String) -> Self {
  let path = @p.Path(s).resolve() catch {
    CurrentDirectoryUnavailable =>
      abort("Unable to determine the current directory.")
  }
  SourcePath(path.0)
}

///|
pub impl Show for SourcePath with fn output(self, buf) {
  buf.write_string(self.0)
}

///|
pub extend SourcePath with Show::{output, to_string}

///|
pub fn SourcePath::join(a : Self, b : String) -> Self {
  @p.Path(a.0).join(@p.Path(b)).normalize().0
}

///|
pub fn SourcePath::relative(a : Self, base : SourcePath) -> String {
  let path = @p.Path(a.0).relative(base=@p.Path(base.0)) catch {
    CurrentDirectoryUnavailable =>
      abort("Unable to determine the current directory.")
  }
  path.0
}
