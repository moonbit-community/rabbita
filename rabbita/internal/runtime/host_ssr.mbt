///|
struct SSRHost {
  task_queue : Queue[(@cmd.Op, @cmd.Extension)]
  transcript : Map[String, Json]
  scope : @duplix.ScopeId
  mut document : @vdom.VDom?
  mut url_request : @cmd.Injector[String]?
  mut url_changed : @cmd.Injector[String]
  base_uri : String
  path : String
  stores : @slotmap.SlotMap[Store]
}

///|
pub fn SSRHost::render_to_string(
  self : Self,
  head : Array[@vdom.VNode],
) -> String {
  let document = self.document.unwrap()
  guard! document.vnode
    is Elem("html", _, Array([Elem("head", _, Array(metadata), ..), ..]), ..)
  metadata.append(head)
  let transcript = Json::object(self.transcript).stringify(escape_slash=true)
  let props = @vdom.Props::new(
    { "id": RABBITA_TRANSCRIPT_ID, "type": "application/json" },
    {},
    {},
    {},
  )
  metadata.push(
    @vdom.VNode::elem("script", props, Array([@vdom.VNode::text(transcript)])),
  )
  document.to_string()
}

///|
pub async fn SSRHost::SSRHost(
  base_uri~ : String,
  path~ : String,
  builder : GraphBuilder,
) -> Self {
  let (host, output) = @duplix.with_scope(scope => {
    let host = SSRHost::{
      task_queue: Queue([]),
      document: None,
      url_request: None,
      url_changed: _ => @cmd.none,
      base_uri: base_uri.trim_end(chars="/").to_owned(),
      path,
      transcript: Map([]),
      stores: SlotMap(),
      scope,
    }
    (host, ambient_host.protect(host, builder))
  })
  errdefer Host::cleanup(host)
  let cmd = Context::inject_url_changed(host, host.base_uri + host.path)
  Scheduler::queue_command(host, cmd)

  let vnode = for ;; {
    host.drain_task()
    let tmp = ambient_host.protect(host, () => output.read())
    if host.task_queue.is_empty() {
      break tmp
    }
  }

  host.document = Some(@vdom.VDom::initialize(vnode, host))
  host
}

///|
async fn SSRHost::drain_task(host : Self) -> Unit {
  @async.with_task_group(group => {
    fn run(op, extension) {
      let runner = @cmd.runner(@key.key, op)
      try runner.settle(extension, host) catch {
        Unhandled =>
          try runner.invoke(extension, host) catch {
            Unhandled => ()
          } noraise {
            None => ()
            Ready(cmd) => Scheduler::queue_command(host, cmd)
            Async(f) =>
              group.spawn_bg(() => Scheduler::queue_command(host, f()))
            LegacyEffect(Immediately, f) => f(host)
            AfterLayout(_) | LegacyEffect(AfterRender, _) => ()
          }
      } noraise {
        None => ()
        Ready((value, cmd)) => {
          try runner.identify(extension) catch {
            Unhandled => ()
          } noraise {
            key => host.transcript[key] = value
          }
          Scheduler::queue_command(host, cmd)
        }
        Async(f) =>
          group.spawn_bg(() => {
            try f() catch {
              @cmd.HydrateExn::Fallback => ()
              error => raise error
            } noraise {
              (value, cmd) => {
                try runner.identify(extension) catch {
                  Unhandled => ()
                } noraise {
                  key => host.transcript[key] = value
                }
                Scheduler::queue_command(host, cmd)
              }
            }
          })
        LegacyEffect(Immediately, f) => f(host)
        AfterLayout(_) | LegacyEffect(AfterRender, _) => ()
      }
    }
    while host.task_queue.pop() is Some((op, extension)) {
      if handle_message(host, extension) {
        continue
      }
      run(op, extension)
    }
  })
}

///|
pub impl Host for SSRHost with fn flush(self) {
  ignore(self)
}

///|
pub extend SSRHost with Host::{cleanup, flush, get_stores}

///|
pub impl Host for SSRHost with fn get_stores(self) {
  self.stores
}

///|
pub impl Host for SSRHost with fn cleanup(self) {
  self.scope.cleanup()
}

///|
pub impl Scheduler for SSRHost with fn queue_command(self, cmd) {
  let tasks = @cmd.flatten(@key.key, cmd)
  for task in tasks {
    self.task_queue.push(task)
  }
}

///|
pub extend SSRHost with Scheduler::{
  add,
  queue_command,
  set_url_changed_injector,
  set_url_request_injector,
}

///|
pub impl Scheduler for SSRHost with fn set_url_changed_injector(self, injector) {
  self.url_changed = injector
}

///|
pub impl Scheduler for SSRHost with fn set_url_request_injector(self, injector) {
  self.url_request = injector
}

///|
pub impl Context for SSRHost with fn get_base_uri(self) {
  // SSR uses the request URL, independent of any rendered <base href>.
  self.base_uri + self.path
}

///|
pub extend SSRHost with Context::{
  get_base_uri,
  inject_url_changed,
  inject_url_request,
}

///|
pub impl Context for SSRHost with fn inject_url_changed(self, url) {
  (self.url_changed)(url)
}

///|
pub impl Context for SSRHost with fn inject_url_request(self, url) {
  self.url_request.map(inject => inject(url))
}
