///|
/// Agent instructions, provider validation, SQLite conversation history
/// (`lorca_thread_messages`), sandboxed filesystem toolkit (`FileSandbox`),
/// and bot reply + handoff pipeline (`example-lorca/src/agent/*` port).

///|
pub const MAX_REPLY_CHARS : Int32 = 20000

///|
pub const MAX_TOOL_READ_CHARS : Int32 = 16384

///|
pub(all) struct BotProfile {
  id : String
  name : String
  instructions : String
  provider : String
  model : String?
}

///|
pub fn instructions(bot : Bot, tools_enabled : Bool) -> String {
  let parts : Array[String] = [
    "You are \{bot.name} in a shared chat room with the user and other bots.",
    bot.description,
    "Reply with the answer only. Do not repeat the question. Do not use Markdown headings.",
  ]
  if tools_enabled {
    parts.push(
      "You can read and write files in your own data directory with the available tools. Read a file before changing it, and report what you did in one sentence.",
    )
  }
  parts.join(" ")
}

///|
pub fn known_provider_model(provider : String) -> String? {
  match provider {
    "deepseek" => Some("deepseek-chat")
    "anthropic" => Some("claude-sonnet-4-5")
    "chatgpt" => Some("gpt-4o")
    "grok" => Some("grok-3")
    _ => None
  }
}

///|
pub fn validate_reply_model(
  bot : BotProfile,
  api_key : String,
) -> Result[String, String] {
  let trimmed = api_key.trim().to_owned()
  if trimmed.length() == 0 {
    return Err("\{bot.name} has no API key. Add one in Settings.")
  }
  match known_provider_model(bot.provider) {
    Some(default_model) =>
      match bot.model {
        Some(m) if m.trim().length() > 0 => Ok(m)
        _ => Ok(default_model)
      }
    None => Err("No endpoint is configured for the \{bot.provider} provider.")
  }
}

///|
pub fn failure_text(message : String, error_tag : String) -> String {
  let trimmed = message.trim().to_owned()
  let detail = if trimmed.length() > 0 { trimmed } else { error_tag }
  "The run failed: \{detail}"
}

// ---------------------------------------------------------------------------
// SQLite Conversation History (`lorca_thread_messages`, retention: on-success)
// ---------------------------------------------------------------------------

///|
#derive(Eq)
pub(all) struct HistoryMessage {
  role : String
  content : String
}

///|
#derive(Eq)
pub(all) suberror HistoryError {
  StorageError(String)
  EncodingError(String)
}

///|
pub struct AgentHistoryStore {
  conn : &@caps_db.SqliteConn
  mut table_ready : Bool
}

///|
pub fn AgentHistoryStore::open(
  db_name~ : String = "lorca",
) -> Result[AgentHistoryStore, String] {
  match @caps_bundle.db_open(db_name) {
    Ok(conn) => Ok({ conn, table_ready: false, })
    Err(e) => Err(e)
  }
}

///|
pub fn AgentHistoryStore::from_conn(
  conn : &@caps_db.SqliteConn,
) -> AgentHistoryStore {
  { conn, table_ready: false, }
}

///|
fn AgentHistoryStore::ensure_table(
  self : AgentHistoryStore,
) -> Unit raise HistoryError {
  if self.table_ready {
    return
  }
  self.conn.exec(
    "CREATE TABLE IF NOT EXISTS lorca_thread_messages (thread_id TEXT NOT NULL, seq INTEGER NOT NULL, message TEXT NOT NULL, PRIMARY KEY (thread_id, seq));",
  ) catch {
    e => raise StorageError("the history table is unavailable: \{e}")
  }
  self.table_ready = true
}

///|
fn encode_history_message(msg : HistoryMessage) -> String {
  let m : Map[String, Json] = Map([])
  m.set("role", Json::string(msg.role))
  m.set("content", Json::string(msg.content))
  Json::object(m).stringify()
}

///|
fn decode_history_message(raw : String) -> HistoryMessage raise HistoryError {
  let parsed = @json.parse(raw) catch {
    e => raise EncodingError("a stored message is not valid JSON: \{e}")
  }
  match parsed {
    Object(m) => {
      let role = match m.get("role") {
        Some(String(r)) => r
        _ => raise EncodingError("a stored message is missing role")
      }
      let content = match m.get("content") {
        Some(String(c)) => c
        _ => raise EncodingError("a stored message is missing content")
      }
      { role, content, }
    }
    _ => raise EncodingError("a stored message is not a JSON object")
  }
}

///|
pub fn AgentHistoryStore::load_thread(
  self : AgentHistoryStore,
  thread_id : String,
) -> Array[HistoryMessage] raise HistoryError {
  self.ensure_table()
  let stmt = self.conn.prepare(
    "SELECT message FROM lorca_thread_messages WHERE thread_id = ? ORDER BY seq;",
  ) catch {
    e => raise StorageError("the thread could not be read: \{e}")
  }
  stmt.bind(1, @caps_db.SqlValue::Text(thread_id)) catch {
    e => {
      stmt.finalize()
      raise StorageError("the thread could not be bound: \{e}")
    }
  }
  let rows = stmt.rows() catch {
    e => {
      stmt.finalize()
      raise StorageError("the thread could not be queried: \{e}")
    }
  }
  stmt.finalize()
  let out : Array[HistoryMessage] = []
  for row in rows {
    match row.get_text(0) {
      Some(raw) => {
        let msg = decode_history_message(raw)
        if msg.role != "system" {
          out.push(msg)
        }
      }
      None =>
        raise StorageError("missing message column in lorca_thread_messages")
    }
  }
  out
}

///|
pub fn AgentHistoryStore::commit_messages(
  self : AgentHistoryStore,
  thread_id : String,
  messages : Array[HistoryMessage],
) -> Unit raise HistoryError {
  self.ensure_table()
  let conversation = messages.filter(fn(m) { m.role != "system" })
  @caps_db.with_savepoint(self.conn, "lorca_hist_commit", () => {
    let del = self.conn.prepare(
      "DELETE FROM lorca_thread_messages WHERE thread_id = ?;",
    )
    del.bind(1, @caps_db.SqlValue::Text(thread_id))
    ignore(del.step())
    del.finalize()

    for seq in 0..<conversation.length() {
      let encoded = encode_history_message(conversation[seq])
      let ins = self.conn.prepare(
        "INSERT INTO lorca_thread_messages (thread_id, seq, message) VALUES (?, ?, ?);",
      )
      ins.bind_all([
        @caps_db.SqlValue::Text(thread_id),
        @caps_db.SqlValue::Int64(seq.to_int64()),
        @caps_db.SqlValue::Text(encoded),
      ])
      ignore(ins.step())
      ins.finalize()
    }
  }) catch {
    e => raise StorageError("the history could not be written: \{e}")
  }
}

///|
pub fn AgentHistoryStore::append_turn(
  self : AgentHistoryStore,
  thread_id : String,
  user_text : String,
  assistant_text : String,
) -> Unit raise HistoryError {
  let existing = self.load_thread(thread_id)
  existing.push({ role: "user", content: user_text, })
  existing.push({ role: "assistant", content: assistant_text, })
  self.commit_messages(thread_id, existing)
}

// ---------------------------------------------------------------------------
// Sandboxed Filesystem Toolkit (`holt/app/sandbox`)
// ---------------------------------------------------------------------------

///|
fn describe_sandbox_error(err : @sandbox.SandboxError, path : String) -> String {
  match err {
    NotFound(_) => "no such file: \{path}"
    AccessDenied(m) => "permission denied: \{m}"
    PathEscape(p) => "bad argument: \{p}"
    UnmountedGrant(p) => "unmounted grant: \{p}"
    QuotaExceeded(got, cap) => "quota exceeded: \{got}/\{cap}"
    IoFailed(m) => m
  }
}

///|
pub fn tool_read_text_file(
  sandbox : @sandbox.FileSandbox,
  mounted : Bool,
  path : String,
) -> String {
  if !mounted {
    return "error: filesystem is not mounted"
  }
  let text = sandbox.read_text(path) catch {
    e => return "error: \{describe_sandbox_error(e, path)}"
  }
  if text.length() <= MAX_TOOL_READ_CHARS {
    text
  } else {
    let head = text[:MAX_TOOL_READ_CHARS].to_owned()
    "\{head}\n… truncated at \{MAX_TOOL_READ_CHARS} characters"
  }
}

///|
pub fn tool_list_directory(
  sandbox : @sandbox.FileSandbox,
  mounted : Bool,
  dir~ : String = "",
) -> String {
  if !mounted {
    return "error: filesystem is not mounted"
  }
  let root = if dir == "." { "" } else { dir }
  let entries = sandbox.list_dir(dir=root) catch {
    e => return "error: \{describe_sandbox_error(e, dir)}"
  }
  if entries.length() == 0 {
    let label = if dir == "" { "." } else { dir }
    "\{label} is empty"
  } else {
    let sorted = entries.copy()
    sorted.sort()
    sorted.join("\n")
  }
}

///|
pub fn tool_write_file(
  sandbox : @sandbox.FileSandbox,
  mounted : Bool,
  path : String,
  content : String,
) -> String {
  if !mounted {
    return "error: filesystem is not mounted"
  }
  sandbox.write_text(path, content) catch {
    e => return "error: \{describe_sandbox_error(e, path)}"
  }
  "wrote \{path} (\{content.length()} characters)"
}

///|
pub fn evaluate_tool_rule(
  tool_id : String,
  rules : Array[Rule],
  auto_review : Bool,
) -> RuleBehavior {
  if !auto_review {
    return Ask
  }
  for r in rules {
    if r.tool != "" && (r.tool == tool_id || tool_id.has_suffix("/" + r.tool)) {
      return r.behavior
    }
  }
  Allow
}

///|
pub fn dispatch_sandbox_tool(
  sandbox : @sandbox.FileSandbox,
  mounted : Bool,
  filesystem_enabled : Bool,
  tool_name : String,
  path : String,
  content : String,
  rules : Array[Rule],
  auto_review : Bool,
) -> Result[String, String] {
  if !filesystem_enabled {
    return Err("filesystem plugin is disabled")
  }
  let policy = evaluate_tool_rule("filesystem/" + tool_name, rules, auto_review)
  if policy == Deny {
    return Err("error: denied by auto-review rule")
  }
  match tool_name {
    "read_text_file" => Ok(tool_read_text_file(sandbox, mounted, path))
    "list_directory" => Ok(tool_list_directory(sandbox, mounted, dir=path))
    "write_file" => Ok(tool_write_file(sandbox, mounted, path, content))
    _ => Err("unknown tool: \{tool_name}")
  }
}

// ---------------------------------------------------------------------------
// Reply & Handoff Pipeline
// ---------------------------------------------------------------------------

///|
pub(all) struct ReplyExecutionResult {
  state : MsgState
  text : String
  phases : Array[String]
  handoff : (String, String)? // (target_bot_id, handoff_brief)
}

///|
fn detect_handoff_target(
  prompt : String,
  speaker : Bot,
  bots : Array[Bot],
) -> Bot? {
  let lower = prompt.to_lower()
  if !lower.contains("ask ") &&
    !lower.contains("handoff") &&
    !lower.contains("delegate") &&
    !lower.contains("@") {
    return None
  }
  for candidate in bots {
    if candidate.id == speaker.id {
      continue
    }
    let short_name = match candidate.name.find("·") {
      Some(idx) => candidate.name[:idx].trim().to_owned().to_lower()
      None => candidate.name.to_lower()
    }
    if short_name != "" && lower.contains(short_name) {
      return Some(candidate)
    }
  }
  None
}

///|
fn parse_first_word_arg(rest : String) -> (String, String) {
  let trimmed = rest.trim().to_owned()
  match trimmed.find(" ") {
    Some(idx) => {
      let first = trimmed[:idx].trim().to_owned()
      let tail = trimmed[idx + 1:].trim().to_owned()
      (first, tail)
    }
    None => (trimmed, "")
  }
}

///|
pub fn execute_bot_reply(
  chat : Chat,
  bot : Bot,
  prompt : String,
  bots : Array[Bot],
  devices : Array[Device],
  keys : Map[String, String],
  plugins : Array[Plugin],
  rules : Array[Rule],
  auto_review : Bool,
  sandbox : @sandbox.FileSandbox,
  fs_mounted : Bool,
  history : AgentHistoryStore?,
) -> ReplyExecutionResult {
  // 1. Check runner availability
  for dev in devices {
    if dev.id == bot.runner && dev.status == Offline {
      return {
        state: Complete,
        text: "\{dev.name} is offline. \{bot.name}'s turn is queued and will run when that runner reconnects.",
        phases: [],
        handoff: None,
      }
    }
  }

  // 2. Validate provider + API key
  let tools_on = plugins.any(fn(p) { p.id == "filesystem" && p.enabled })
  let profile : BotProfile = {
    id: bot.id,
    name: bot.name,
    instructions: instructions(bot, tools_on),
    provider: bot.provider,
    model: None,
  }
  let api_key = keys.get(bot.provider).unwrap_or("")
  let model_name = match validate_reply_model(profile, api_key) {
    Ok(m) => m
    Err(err_msg) =>
      return { state: Failed, text: err_msg, phases: [], handoff: None, }
  }

  let phases : Array[String] = ["Thinking"]
  let trimmed_prompt = prompt.trim().to_owned()
  let lower = trimmed_prompt.to_lower()

  // 3. Tool-assisted commands over FileSandbox when filesystem plugin is enabled
  let mut reply_text = ""
  if tools_on && lower.has_prefix("read ") {
    let path = trimmed_prompt[5:].trim().to_owned()
    phases.push("Running read_text_file")
    let out = match
      dispatch_sandbox_tool(
        sandbox, fs_mounted, true, "read_text_file", path, "", rules, auto_review,
      ) {
      Ok(s) => s
      Err(e) => e
    }
    phases.push("Ran read_text_file")
    reply_text = if out.has_prefix("error:") {
      "Could not read `\{path}`: \{out}"
    } else {
      "Read `\{path}`:\n```\n\{out}\n```"
    }
  } else if tools_on && lower.has_prefix("write ") {
    let (path, content) = parse_first_word_arg(trimmed_prompt[6:].to_owned())
    phases.push("Running write_file")
    let out = match
      dispatch_sandbox_tool(
        sandbox, fs_mounted, true, "write_file", path, content, rules, auto_review,
      ) {
      Ok(s) => s
      Err(e) => e
    }
    phases.push("Ran write_file")
    reply_text = out
  } else if tools_on && (lower == "list" || lower.has_prefix("list ")) {
    let dir = if trimmed_prompt.length() > 4 {
      trimmed_prompt[5:].trim().to_owned()
    } else {
      ""
    }
    phases.push("Running list_directory")
    let out = match
      dispatch_sandbox_tool(
        sandbox, fs_mounted, true, "list_directory", dir, "", rules, auto_review,
      ) {
      Ok(s) => s
      Err(e) => e
    }
    phases.push("Ran list_directory")
    reply_text = out
  } else {
    // 4. Handoff detection or structured conversational reply
    match detect_handoff_target(prompt, bot, bots) {
      Some(target) => {
        let brief = "Handle request from user: \{prompt}"
        return {
          state: Complete,
          text: "\{target.name} has the brief. I'll track the follow-up here.",
          phases,
          handoff: Some((target.id, brief)),
        }
      }
      None => {
        let hist_count = match history {
          Some(h) => {
            let loaded = h.load_thread(chat.id) catch { _ => [] }
            loaded.length()
          }
          None => 0
        }
        let ctx_note = if hist_count > 0 {
          " (continuing thread · \{hist_count} prior turns)"
        } else {
          ""
        }
        let truncated = if trimmed_prompt.length() > MAX_REPLY_CHARS {
          trimmed_prompt[:MAX_REPLY_CHARS].to_owned()
        } else {
          trimmed_prompt
        }
        reply_text = "[\{model_name}] \{bot.name}: Ready on \"\{truncated}\"\{ctx_note}."
      }
    }
  }

  // 5. Commit successful conversation turn to SQLite AgentHistoryStore
  match history {
    Some(h) => h.append_turn(chat.id, prompt, reply_text) catch { _ => () }
    None => ()
  }

  { state: Complete, text: reply_text, phases, handoff: None, }
}
