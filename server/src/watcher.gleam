// The listener starts exactly one watcher. A blocking build serializes
// rebuilds; comparing against the pre-build snapshot catches edits in flight.
type Snapshot

type Build {
  Published(#(String, String), String)
  Failed(#(String, String))
}

@external(erlang, "preview_watch", "snapshot")
fn snapshot(source: #(String, String)) -> Snapshot

@external(erlang, "preview_watch", "build")
fn build(executable: String, source: #(String, String)) -> Build

@external(erlang, "preview_watch", "publish")
fn publish(root: String) -> Nil

@external(erlang, "timer", "sleep")
fn sleep(milliseconds: Int) -> Nil

pub fn start(executable: String, source: #(String, String)) -> fn() -> Nil {
  let initial = snapshot(source)
  fn() { watch(executable, source, initial, False) }
}

fn watch(
  executable: String,
  source: #(String, String),
  previous: Snapshot,
  pending: Bool,
) -> Nil {
  sleep(200)
  let current = snapshot(source)
  case current == previous, pending {
    False, _ -> watch(executable, source, current, True)
    True, False -> watch(executable, source, current, False)
    True, True -> {
      let next = case build(executable, source) {
        Published(new_source, output) -> {
          publish(output)
          new_source
        }
        Failed(new_source) -> new_source
      }
      let baseline = case next == source {
        True -> current
        False -> snapshot(next)
      }
      watch(executable, next, baseline, False)
    }
  }
}
