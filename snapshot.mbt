///|
/// Snapshot revival, JSON serialization/deserialization, and sandboxed
/// persistence (`lorca/state.json` over `holt/app/sandbox`).

///|
pub fn revive_snapshot(snapshot : Snapshot) -> (Snapshot, Bool) {
  let mut any_changed = false
  let next_chats : Array[Chat] = []
  for chat in snapshot.chats {
    let mut chat_changed = false
    let next_msgs : Array[Msg] = []
    for m in chat.messages {
      let stalled = m.state == Thinking
      if !stalled && m.phase is None {
        next_msgs.push(m)
      } else {
        chat_changed = true
        if stalled {
          next_msgs.push({
            ..m,
            phase: None,
            state: Failed,
            text: if m.text.length() > 0 {
              m.text
            } else {
              STOPPED_MSG
            },
          })
        } else {
          next_msgs.push({ ..m, phase: None, })
        }
      }
    }
    if chat_changed {
      any_changed = true
      next_chats.push({ ..chat, messages: next_msgs, })
    } else {
      next_chats.push(chat)
    }
  }
  if any_changed {
    ({ ..snapshot, chats: next_chats, }, true)
  } else {
    (snapshot, false)
  }
}

///|
fn j_obj(pairs : Array[(String, Json)]) -> Json {
  let m : Map[String, Json] = Map([])
  for kv in pairs {
    m.set(kv.0, kv.1)
  }
  Json::object(m)
}

///|
pub fn snapshot_to_json(snap : Snapshot) -> String {
  let keys_m : Map[String, Json] = Map([])
  snap.keys.each(fn(k, v) { keys_m.set(k, Json::string(v)) })

  let bots_j = snap.bots.map(fn(b) {
    j_obj([
      ("id", Json::string(b.id)),
      ("name", Json::string(b.name)),
      ("description", Json::string(b.description)),
      ("accent", Json::string(b.accent.to_str())),
      ("provider", Json::string(b.provider)),
      ("runner", Json::string(b.runner)),
    ])
  })
  let devices_j = snap.devices.map(fn(d) {
    j_obj([
      ("id", Json::string(d.id)),
      ("name", Json::string(d.name)),
      ("model", Json::string(d.model)),
      ("os", Json::string(d.os)),
      ("status", Json::string(d.status.to_str())),
      ("here", Json::boolean(d.here)),
    ])
  })
  let providers_j = snap.providers.map(fn(p) {
    j_obj([
      ("kind", Json::string(p.kind)),
      ("name", Json::string(p.name)),
      ("connected", Json::boolean(p.connected)),
      ("detail", Json::string(p.detail)),
    ])
  })
  let plugins_j = snap.plugins.map(fn(pl) {
    let tools_j = pl.tools.map(fn(t) {
      j_obj([
        ("name", Json::string(t.name)),
        ("description", Json::string(t.description)),
        ("readOnly", Json::boolean(t.read_only)),
      ])
    })
    j_obj([
      ("id", Json::string(pl.id)),
      ("name", Json::string(pl.name)),
      ("description", Json::string(pl.description)),
      ("state", Json::string(pl.state.to_str())),
      ("detail", Json::string(pl.detail)),
      ("enabled", Json::boolean(pl.enabled)),
      ("tools", Json::array(tools_j)),
    ])
  })
  let rules_j = snap.rules.map(fn(r) {
    j_obj([
      ("id", Json::string(r.id)),
      ("text", Json::string(r.text)),
      ("behavior", Json::string(r.behavior.to_str())),
      ("tool", Json::string(r.tool)),
    ])
  })
  let routines_j = snap.routines.map(fn(rt) {
    j_obj([
      ("id", Json::string(rt.id)),
      ("botId", Json::string(rt.bot_id)),
      ("name", Json::string(rt.name)),
      ("prompt", Json::string(rt.prompt)),
      ("schedule", Json::string(rt.schedule)),
      ("enabled", Json::boolean(rt.enabled)),
      ("outcome", Json::string(rt.outcome)),
    ])
  })
  let chats_j = snap.chats.map(fn(c) {
    let msgs_j = c.messages.map(fn(m) {
      let pairs : Array[(String, Json)] = [
        ("id", Json::string(m.id)),
        ("author", Json::string(m.author)),
        ("kind", Json::string(m.kind.to_str())),
        ("text", Json::string(m.text)),
        ("at", Json::number(m.at.to_double())),
        ("state", Json::string(m.state.to_str())),
      ]
      match m.phase {
        Some(p) => pairs.push(("phase", Json::string(p)))
        None => ()
      }
      match m.reply {
        Some(r) => pairs.push(("reply", Json::string(r)))
        None => ()
      }
      j_obj(pairs)
    })
    j_obj([
      ("id", Json::string(c.id)),
      ("kind", Json::string(c.kind.to_str())),
      ("title", Json::string(c.title)),
      ("description", Json::string(c.description)),
      ("botIds", Json::array(c.bot_ids.map(Json::string))),
      ("pinned", Json::boolean(c.pinned)),
      ("sortKey", Json::number(c.sort_key.to_double())),
      ("unread", Json::number(c.unread.to_double())),
      ("createdAt", Json::number(c.created_at.to_double())),
      ("messages", Json::array(msgs_j)),
    ])
  })
  let prefs_j = j_obj([
    ("hadIdentity", Json::boolean(snap.prefs.had_identity)),
    ("appearance", Json::string(snap.prefs.appearance.to_str())),
    ("sendOnReturn", Json::boolean(snap.prefs.send_on_return)),
    ("showTimestamps", Json::boolean(snap.prefs.show_timestamps)),
    ("showsInspector", Json::boolean(snap.prefs.shows_inspector)),
    ("sidebarCollapsed", Json::boolean(snap.prefs.sidebar_collapsed)),
    ("cliPort", Json::number(snap.prefs.cli_port.to_double())),
    ("relayURL", Json::string(snap.prefs.relay_url)),
    ("selection", Json::string(snap.prefs.selection)),
  ])
  j_obj([
    ("version", Json::number(snap.version.to_double())),
    ("prefs", prefs_j),
    ("bots", Json::array(bots_j)),
    ("devices", Json::array(devices_j)),
    ("providers", Json::array(providers_j)),
    ("keys", Json::object(keys_m)),
    ("plugins", Json::array(plugins_j)),
    ("rules", Json::array(rules_j)),
    ("routines", Json::array(routines_j)),
    ("chats", Json::array(chats_j)),
    ("autoReview", Json::boolean(snap.auto_review)),
    ("deviceId", Json::string(snap.device_id)),
  ]).stringify()
}

///|
fn req_str(m : Map[String, Json], k : String) -> String? {
  match m.get(k) {
    Some(String(s)) => Some(s)
    _ => None
  }
}

///|
fn req_bool(m : Map[String, Json], k : String) -> Bool? {
  match m.get(k) {
    Some(True) => Some(true)
    Some(False) => Some(false)
    _ => None
  }
}

///|
fn req_num(m : Map[String, Json], k : String) -> Double? {
  match m.get(k) {
    Some(Number(n, ..)) => Some(n)
    _ => None
  }
}

///|
pub fn snapshot_from_json(raw : String) -> Snapshot? {
  let parsed = @json.parse(raw) catch { _ => return None }
  let root = match parsed {
    Object(m) => m
    _ => return None
  }
  match req_num(root, "version") {
    Some(v) if v.to_int() == 1 => ()
    _ => return None
  }
  let prefs_obj = match root.get("prefs") {
    Some(Object(m)) => m
    _ => return None
  }
  let had_identity = match req_bool(prefs_obj, "hadIdentity") {
    Some(b) => b
    None => return None
  }
  let appearance = match req_str(prefs_obj, "appearance") {
    Some(s) =>
      match appearance_from_str(s) {
        Some(a) => a
        None => return None
      }
    None => return None
  }
  let send_on_return = match req_bool(prefs_obj, "sendOnReturn") {
    Some(b) => b
    None => return None
  }
  let show_timestamps = match req_bool(prefs_obj, "showTimestamps") {
    Some(b) => b
    None => return None
  }
  let shows_inspector = match req_bool(prefs_obj, "showsInspector") {
    Some(b) => b
    None => return None
  }
  let sidebar_collapsed = match req_bool(prefs_obj, "sidebarCollapsed") {
    Some(b) => b
    None => return None
  }
  let cli_port = match req_num(prefs_obj, "cliPort") {
    Some(n) => n.to_int()
    None => return None
  }
  let relay_url = match req_str(prefs_obj, "relayURL") {
    Some(s) => s
    None => return None
  }
  let selection = match req_str(prefs_obj, "selection") {
    Some(s) => s
    None => return None
  }
  let prefs : Prefs = {
    had_identity,
    appearance,
    send_on_return,
    show_timestamps,
    shows_inspector,
    sidebar_collapsed,
    cli_port,
    relay_url,
    selection,
  }

  let bots : Array[Bot] = []
  match root.get("bots") {
    Some(Array(arr)) =>
      for item in arr {
        match item {
          Object(bm) => {
            let id = match req_str(bm, "id") {
              Some(x) => x
              None => return None
            }
            let name = match req_str(bm, "name") {
              Some(x) => x
              None => return None
            }
            let description = match req_str(bm, "description") {
              Some(x) => x
              None => return None
            }
            let accent = match req_str(bm, "accent") {
              Some(x) => accent_from_str(x)
              None => return None
            }
            let provider = match req_str(bm, "provider") {
              Some(x) => x
              None => return None
            }
            let runner = match req_str(bm, "runner") {
              Some(x) => x
              None => return None
            }
            bots.push({ id, name, description, accent, provider, runner, })
          }
          _ => return None
        }
      }
    _ => return None
  }

  let devices : Array[Device] = []
  match root.get("devices") {
    Some(Array(arr)) =>
      for item in arr {
        match item {
          Object(dm) => {
            let id = match req_str(dm, "id") {
              Some(x) => x
              None => return None
            }
            let name = match req_str(dm, "name") {
              Some(x) => x
              None => return None
            }
            let model = match req_str(dm, "model") {
              Some(x) => x
              None => return None
            }
            let os = match req_str(dm, "os") {
              Some(x) => x
              None => return None
            }
            let status = match req_str(dm, "status") {
              Some(s) =>
                match device_status_from_str(s) {
                  Some(st) => st
                  None => return None
                }
              None => return None
            }
            let here = match req_bool(dm, "here") {
              Some(b) => b
              None => return None
            }
            devices.push({ id, name, model, os, status, here, })
          }
          _ => return None
        }
      }
    _ => return None
  }

  let providers : Array[Provider] = []
  match root.get("providers") {
    Some(Array(arr)) =>
      for item in arr {
        match item {
          Object(pm) => {
            let kind = match req_str(pm, "kind") {
              Some(x) => x
              None => return None
            }
            let name = match req_str(pm, "name") {
              Some(x) => x
              None => return None
            }
            let connected = match req_bool(pm, "connected") {
              Some(x) => x
              None => return None
            }
            let detail = match req_str(pm, "detail") {
              Some(x) => x
              None => return None
            }
            providers.push({ kind, name, connected, detail, })
          }
          _ => return None
        }
      }
    _ => return None
  }

  let keys : Map[String, String] = Map([])
  match root.get("keys") {
    Some(Object(km)) =>
      km.each(fn(k, v) {
        match v {
          String(s) => keys.set(k, s)
          _ => ()
        }
      })
    None => ()
    _ => return None
  }

  let plugins : Array[Plugin] = []
  match root.get("plugins") {
    Some(Array(arr)) =>
      for item in arr {
        match item {
          Object(pm) => {
            let id = match req_str(pm, "id") {
              Some(x) => x
              None => return None
            }
            let name = match req_str(pm, "name") {
              Some(x) => x
              None => return None
            }
            let description = match req_str(pm, "description") {
              Some(x) => x
              None => return None
            }
            let state = match req_str(pm, "state") {
              Some(s) =>
                match plugin_state_from_str(s) {
                  Some(st) => st
                  None => return None
                }
              None => return None
            }
            let detail = match req_str(pm, "detail") {
              Some(x) => x
              None => return None
            }
            let enabled = match req_bool(pm, "enabled") {
              Some(x) => x
              None => return None
            }
            let tools : Array[PluginTool] = []
            match pm.get("tools") {
              Some(Array(tarr)) =>
                for ti in tarr {
                  match ti {
                    Object(tm) => {
                      let tn = match req_str(tm, "name") {
                        Some(x) => x
                        None => return None
                      }
                      let td = match req_str(tm, "description") {
                        Some(x) => x
                        None => return None
                      }
                      let tro = match req_bool(tm, "readOnly") {
                        Some(x) => x
                        None => return None
                      }
                      tools.push({ name: tn, description: td, read_only: tro, })
                    }
                    _ => return None
                  }
                }
              _ => return None
            }
            plugins.push({
              id,
              name,
              description,
              state,
              detail,
              enabled,
              tools,
            })
          }
          _ => return None
        }
      }
    _ => return None
  }

  let rules : Array[Rule] = []
  match root.get("rules") {
    Some(Array(arr)) =>
      for item in arr {
        match item {
          Object(rm) => {
            let id = match req_str(rm, "id") {
              Some(x) => x
              None => return None
            }
            let text = match req_str(rm, "text") {
              Some(x) => x
              None => return None
            }
            let behavior = match req_str(rm, "behavior") {
              Some(s) =>
                match rule_behavior_from_str(s) {
                  Some(b) => b
                  None => return None
                }
              None => return None
            }
            let tool = match req_str(rm, "tool") {
              Some(x) => x
              None => return None
            }
            rules.push({ id, text, behavior, tool, })
          }
          _ => return None
        }
      }
    _ => return None
  }

  let routines : Array[Routine] = []
  match root.get("routines") {
    Some(Array(arr)) =>
      for item in arr {
        match item {
          Object(rm) => {
            let id = match req_str(rm, "id") {
              Some(x) => x
              None => return None
            }
            let bot_id = match req_str(rm, "botId") {
              Some(x) => x
              None => return None
            }
            let name = match req_str(rm, "name") {
              Some(x) => x
              None => return None
            }
            let prompt = match req_str(rm, "prompt") {
              Some(x) => x
              None => return None
            }
            let schedule = match req_str(rm, "schedule") {
              Some(x) => x
              None => return None
            }
            let enabled = match req_bool(rm, "enabled") {
              Some(x) => x
              None => return None
            }
            let outcome = match req_str(rm, "outcome") {
              Some(x) => x
              None => return None
            }
            routines.push({
              id,
              bot_id,
              name,
              prompt,
              schedule,
              enabled,
              outcome,
            })
          }
          _ => return None
        }
      }
    _ => return None
  }

  let chats : Array[Chat] = []
  match root.get("chats") {
    Some(Array(arr)) =>
      for item in arr {
        match item {
          Object(cm) => {
            let id = match req_str(cm, "id") {
              Some(x) => x
              None => return None
            }
            let kind = match req_str(cm, "kind") {
              Some(s) =>
                match chat_kind_from_str(s) {
                  Some(k) => k
                  None => return None
                }
              None => return None
            }
            let title = match req_str(cm, "title") {
              Some(x) => x
              None => return None
            }
            let description = match req_str(cm, "description") {
              Some(x) => x
              None => return None
            }
            let bot_ids : Array[String] = []
            match cm.get("botIds") {
              Some(Array(barr)) =>
                for bi in barr {
                  match bi {
                    String(s) => bot_ids.push(s)
                    _ => return None
                  }
                }
              _ => return None
            }
            let pinned = match req_bool(cm, "pinned") {
              Some(x) => x
              None => return None
            }
            let sort_key = match req_num(cm, "sortKey") {
              Some(n) => n.to_int()
              None => 0
            }
            let unread = match req_num(cm, "unread") {
              Some(n) => n.to_int()
              None => return None
            }
            let created_at = match req_num(cm, "createdAt") {
              Some(n) => n.to_int64()
              None => return None
            }
            let messages : Array[Msg] = []
            match cm.get("messages") {
              Some(Array(marr)) =>
                for mi in marr {
                  match mi {
                    Object(mm) => {
                      let mid = match req_str(mm, "id") {
                        Some(x) => x
                        None => return None
                      }
                      let author = match req_str(mm, "author") {
                        Some(x) => x
                        None => return None
                      }
                      let mkind = match req_str(mm, "kind") {
                        Some(s) =>
                          match msg_kind_from_str(s) {
                            Some(k) => k
                            None => return None
                          }
                        None => return None
                      }
                      let text = match req_str(mm, "text") {
                        Some(x) => x
                        None => return None
                      }
                      let at = match req_num(mm, "at") {
                        Some(n) => n.to_int64()
                        None => return None
                      }
                      let mstate = match req_str(mm, "state") {
                        Some(s) =>
                          match msg_state_from_str(s) {
                            Some(st) => st
                            None => return None
                          }
                        None => return None
                      }
                      let phase = req_str(mm, "phase")
                      let reply = req_str(mm, "reply")
                      messages.push({
                        id: mid,
                        author,
                        kind: mkind,
                        text,
                        at,
                        state: mstate,
                        phase,
                        reply,
                      })
                    }
                    _ => return None
                  }
                }
              _ => return None
            }
            chats.push({
              id,
              kind,
              title,
              description,
              bot_ids,
              pinned,
              sort_key,
              unread,
              created_at,
              messages,
            })
          }
          _ => return None
        }
      }
    _ => return None
  }

  let auto_review = match req_bool(root, "autoReview") {
    Some(x) => x
    None => return None
  }
  let device_id = match req_str(root, "deviceId") {
    Some(x) => x
    None => return None
  }

  Some({
    version: 1,
    prefs,
    bots,
    devices,
    providers,
    keys,
    plugins,
    rules,
    routines,
    chats,
    auto_review,
    device_id,
  })
}

///|
pub struct LorcaStorage {
  sandbox : @sandbox.FileSandbox
  mounted : Bool
}

///|
pub fn LorcaStorage::new(
  sandbox~ : @sandbox.FileSandbox = @sandbox.FileSandbox::new(
    root_name="Lorca",
    mode=ReadWrite,
    backend=@caps_bundle.sandbox_backend(""),
  ),
  mounted~ : Bool = true,
) -> LorcaStorage {
  { sandbox, mounted, }
}

///|
pub fn LorcaStorage::load_snapshot(self : LorcaStorage) -> Snapshot? {
  if !self.mounted || !self.sandbox.exists(STATE_FILE) {
    return None
  }
  let text = self.sandbox.read_text(STATE_FILE) catch { _ => return None }
  match snapshot_from_json(text) {
    Some(snap) => Some(revive_snapshot(snap).0)
    None => None
  }
}

///|
pub fn LorcaStorage::save_snapshot(
  self : LorcaStorage,
  snap : Snapshot,
) -> Result[Unit, String] {
  if !self.mounted {
    return Err("could not write \{STATE_FILE}: unmounted fs")
  }
  let json = snapshot_to_json(snap)
  self.sandbox.write_text(STATE_FILE, json) catch {
    e => return Err("could not write \{STATE_FILE}: \{e}")
  }
  Ok(())
}
