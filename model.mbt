///|
/// Domain model, ordering, selection codec, message part mapping, formatting,
/// snapshot JSON codec, revival, and sandboxed state persistence for `example-lorca`.

///|
pub const STATE_FILE : String = "lorca/state.json"

///|
pub const STOPPED_MSG : String = "The run stopped when the app closed."

///|
#derive(Eq)
pub(all) enum Accent {
  Indigo
  Blue
  Teal
  Green
  Orange
  Pink
  Purple
  Red
}

///|
pub fn Accent::to_str(self : Accent) -> String {
  match self {
    Indigo => "indigo"
    Blue => "blue"
    Teal => "teal"
    Green => "green"
    Orange => "orange"
    Pink => "pink"
    Purple => "purple"
    Red => "red"
  }
}

///|
pub fn accent_from_str(s : String) -> Accent {
  match s {
    "blue" => Blue
    "teal" => Teal
    "green" => Green
    "orange" => Orange
    "pink" => Pink
    "purple" => Purple
    "red" => Red
    _ => Indigo
  }
}

///|
pub fn accent_u32(accent : Accent, dark : Bool) -> UInt32 {
  match (accent, dark) {
    (Indigo, false) => 0x5856d6U
    (Indigo, true) => 0x5e5ce6U
    (Blue, false) => 0x007affU
    (Blue, true) => 0x0a84ffU
    (Teal, false) => 0x30b0c7U
    (Teal, true) => 0x40cbe0U
    (Green, false) => 0x34c759U
    (Green, true) => 0x30d158U
    (Orange, false) => 0xff9500U
    (Orange, true) => 0xff9f0aU
    (Pink, false) => 0xff2d55U
    (Pink, true) => 0xff375fU
    (Purple, false) => 0xaf52deU
    (Purple, true) => 0xbf5af2U
    (Red, false) => 0xff3b30U
    (Red, true) => 0xff453aU
  }
}

///|
pub fn accent_hex(accent : Accent, dark : Bool) -> String {
  match (accent, dark) {
    (Indigo, false) => "#5856d6"
    (Indigo, true) => "#5e5ce6"
    (Blue, false) => "#007aff"
    (Blue, true) => "#0a84ff"
    (Teal, false) => "#30b0c7"
    (Teal, true) => "#40cbe0"
    (Green, false) => "#34c759"
    (Green, true) => "#30d158"
    (Orange, false) => "#ff9500"
    (Orange, true) => "#ff9f0a"
    (Pink, false) => "#ff2d55"
    (Pink, true) => "#ff375f"
    (Purple, false) => "#af52de"
    (Purple, true) => "#bf5af2"
    (Red, false) => "#ff3b30"
    (Red, true) => "#ff453a"
  }
}

///|
pub fn all_accents() -> Array[Accent] {
  [Indigo, Blue, Teal, Green, Orange, Pink, Purple, Red]
}

///|
#derive(Eq)
pub(all) enum SettingsPane {
  General
  Providers
  AutoReview
  Plugins
  Bots
  DevicePane
  Advanced
}

///|
pub fn settings_panes() -> Array[SettingsPane] {
  [General, Providers, AutoReview, Plugins, Bots, DevicePane, Advanced]
}

///|
pub fn pane_id(pane : SettingsPane) -> String {
  match pane {
    General => "general"
    Providers => "providers"
    AutoReview => "auto-review"
    Plugins => "plugins"
    Bots => "bots"
    DevicePane => "device"
    Advanced => "advanced"
  }
}

///|
pub fn pane_from_id(id : String) -> SettingsPane? {
  match id {
    "general" => Some(General)
    "providers" => Some(Providers)
    "auto-review" => Some(AutoReview)
    "plugins" => Some(Plugins)
    "bots" => Some(Bots)
    "device" => Some(DevicePane)
    "advanced" => Some(Advanced)
    _ => None
  }
}

///|
pub fn pane_title(pane : SettingsPane) -> String {
  match pane {
    General => "General"
    Providers => "Providers"
    AutoReview => "Auto Review"
    Plugins => "Plugins"
    Bots => "Bots"
    DevicePane => "Device"
    Advanced => "Advanced"
  }
}

///|
#derive(Eq)
pub(all) enum Selection {
  ChatSel(String)
  SettingsSel(SettingsPane)
  MarketplaceSel
}

///|
pub fn encode_selection(sel : Selection) -> String {
  match sel {
    ChatSel(id) => id
    SettingsSel(pane) => "settings:" + pane_id(pane)
    MarketplaceSel => "marketplace"
  }
}

///|
pub fn decode_selection(value : String, chats : Array[Chat]) -> Selection {
  if value == "marketplace" {
    return MarketplaceSel
  }
  if value.has_prefix("settings:") {
    let sub = value[9:].to_owned()
    match pane_from_id(sub) {
      Some(_) => () // falls through to first chat like TS decodeSelection
      None => ()
    }
  }
  for chat in chats {
    if chat.id == value {
      return ChatSel(value)
    }
  }
  if chats.length() > 0 {
    ChatSel(chats[0].id)
  } else {
    MarketplaceSel
  }
}

///|
#derive(Eq)
pub(all) enum DeviceStatus {
  Online
  Offline
}

///|
pub fn DeviceStatus::to_str(self : DeviceStatus) -> String {
  match self {
    Online => "online"
    Offline => "offline"
  }
}

///|
pub fn device_status_from_str(s : String) -> DeviceStatus? {
  match s {
    "online" => Some(Online)
    "offline" => Some(Offline)
    _ => None
  }
}

///|
#derive(Eq)
pub(all) enum PluginState {
  PluginReady
  PluginNeedsAuth
  PluginOff
}

///|
pub fn PluginState::to_str(self : PluginState) -> String {
  match self {
    PluginReady => "ready"
    PluginNeedsAuth => "needs_auth"
    PluginOff => "off"
  }
}

///|
pub fn plugin_state_from_str(s : String) -> PluginState? {
  match s {
    "ready" => Some(PluginReady)
    "needs_auth" => Some(PluginNeedsAuth)
    "off" => Some(PluginOff)
    _ => None
  }
}

///|
#derive(Eq, Debug)
pub(all) enum RuleBehavior {
  Allow
  Ask
  Deny
}

///|
pub fn RuleBehavior::to_str(self : RuleBehavior) -> String {
  match self {
    Allow => "allow"
    Ask => "ask"
    Deny => "deny"
  }
}

///|
pub fn rule_behavior_from_str(s : String) -> RuleBehavior? {
  match s {
    "allow" => Some(Allow)
    "ask" => Some(Ask)
    "deny" => Some(Deny)
    _ => None
  }
}

///|
pub fn RuleBehavior::next(self : RuleBehavior) -> RuleBehavior {
  match self {
    Allow => Ask
    Ask => Deny
    Deny => Allow
  }
}

///|
#derive(Eq)
pub(all) enum MsgKind {
  TextKind
  NoticeKind
  HandoffKind
}

///|
pub fn MsgKind::to_str(self : MsgKind) -> String {
  match self {
    TextKind => "text"
    NoticeKind => "notice"
    HandoffKind => "handoff"
  }
}

///|
pub fn msg_kind_from_str(s : String) -> MsgKind? {
  match s {
    "text" => Some(TextKind)
    "notice" => Some(NoticeKind)
    "handoff" => Some(HandoffKind)
    _ => None
  }
}

///|
#derive(Eq, Debug)
pub(all) enum MsgState {
  Thinking
  Complete
  Failed
}

///|
pub fn MsgState::to_str(self : MsgState) -> String {
  match self {
    Thinking => "thinking"
    Complete => "complete"
    Failed => "failed"
  }
}

///|
pub fn msg_state_from_str(s : String) -> MsgState? {
  match s {
    "thinking" => Some(Thinking)
    "complete" => Some(Complete)
    "failed" => Some(Failed)
    _ => None
  }
}

///|
#derive(Eq)
pub(all) enum ChatKind {
  Dm
  Group
}

///|
pub fn ChatKind::to_str(self : ChatKind) -> String {
  match self {
    Dm => "dm"
    Group => "group"
  }
}

///|
pub fn chat_kind_from_str(s : String) -> ChatKind? {
  match s {
    "dm" => Some(Dm)
    "group" => Some(Group)
    _ => None
  }
}

///|
#derive(Eq)
pub(all) enum AppearancePref {
  SystemPref
  LightPref
  DarkPref
}

///|
pub fn AppearancePref::to_str(self : AppearancePref) -> String {
  match self {
    SystemPref => "system"
    LightPref => "light"
    DarkPref => "dark"
  }
}

///|
pub fn appearance_from_str(s : String) -> AppearancePref? {
  match s {
    "system" => Some(SystemPref)
    "light" => Some(LightPref)
    "dark" => Some(DarkPref)
    _ => None
  }
}

///|
#derive(Eq)
pub(all) struct Bot {
  id : String
  name : String
  description : String
  accent : Accent
  provider : String
  runner : String
}

///|
#derive(Eq)
pub(all) struct Device {
  id : String
  name : String
  model : String
  os : String
  status : DeviceStatus
  here : Bool
}

///|
#derive(Eq)
pub(all) struct Provider {
  kind : String
  name : String
  connected : Bool
  detail : String
}

///|
#derive(Eq)
pub(all) struct PluginTool {
  name : String
  description : String
  read_only : Bool
}

///|
#derive(Eq)
pub(all) struct Plugin {
  id : String
  name : String
  description : String
  state : PluginState
  detail : String
  enabled : Bool
  tools : Array[PluginTool]
}

///|
#derive(Eq)
pub(all) struct Rule {
  id : String
  text : String
  behavior : RuleBehavior
  tool : String
}

///|
#derive(Eq)
pub(all) struct Routine {
  id : String
  bot_id : String
  name : String
  prompt : String
  schedule : String
  enabled : Bool
  outcome : String
}

///|
#derive(Eq)
pub(all) struct Msg {
  id : String
  author : String
  kind : MsgKind
  text : String
  at : Int64
  state : MsgState
  phase : String?
  reply : String?
}

///|
#derive(Eq)
pub(all) struct Chat {
  id : String
  kind : ChatKind
  title : String
  description : String
  bot_ids : Array[String]
  pinned : Bool
  sort_key : Int32
  unread : Int32
  created_at : Int64
  messages : Array[Msg]
}

///|
#derive(Eq)
pub(all) struct Prefs {
  had_identity : Bool
  appearance : AppearancePref
  send_on_return : Bool
  show_timestamps : Bool
  shows_inspector : Bool
  sidebar_collapsed : Bool
  cli_port : Int32
  relay_url : String
  selection : String
}

///|
#derive(Eq)
pub(all) struct CatalogItem {
  id : String
  name : String
  blurb : String
}

///|
#derive(Eq)
pub(all) struct Snapshot {
  version : Int32
  prefs : Prefs
  bots : Array[Bot]
  devices : Array[Device]
  providers : Array[Provider]
  keys : Map[String, String]
  plugins : Array[Plugin]
  rules : Array[Rule]
  routines : Array[Routine]
  chats : Array[Chat]
  auto_review : Bool
  device_id : String
}

///|
#derive(Eq)
pub(all) enum DialogKind {
  BotDialog
  DeleteDialog
  RuleDialog
  RenameDialog
}

// ---------------------------------------------------------------------------
// Formatting & Display Helpers
// ---------------------------------------------------------------------------

///|
pub fn plain(text : String) -> String {
  let no_bold = text.replace_all(old="**", new="")
  let no_tick = no_bold.replace_all(old="`", new="")
  for part in no_tick.split("\n") {
    return part.to_owned()
  }
  ""
}

///|
#derive(Eq, Debug)
pub(all) struct RenderedLine {
  text : String
  mono : Bool
}

///|
pub fn code_lines(text : String) -> Array[RenderedLine] {
  let out : Array[RenderedLine] = []
  let mut mono = false
  for raw_view in text.split("\n") {
    if raw_view.trim().has_prefix("```") {
      mono = !mono
      continue
    }
    out.push({ text: raw_view.to_owned(), mono, })
  }
  if out.length() > 0 {
    out
  } else {
    [{ text: "", mono: false, }]
  }
}

///|
pub fn chat_title(chat : Chat, bots : Array[Bot]) -> String {
  if chat.title.length() > 0 {
    return chat.title
  }
  if chat.bot_ids.length() == 0 {
    return "Chat"
  }
  let names : Array[String] = []
  for id in chat.bot_ids {
    let mut found = "Bot"
    for b in bots {
      if b.id == id {
        found = b.name
        break
      }
    }
    names.push(found)
  }
  let joined = names.join(", ")
  if joined == "" {
    "Chat"
  } else {
    joined
  }
}

///|
pub fn chat_preview(chat : Chat) -> String {
  if chat.messages.length() == 0 {
    return "No messages"
  }
  let last = chat.messages[chat.messages.length() - 1]
  if last.state == Thinking {
    return "Thinking…"
  }
  plain(last.text)
}

///|
pub fn avatar_glyph(name : String) -> String {
  let trimmed = name.trim().to_owned()
  if trimmed.length() == 0 {
    return "?"
  }
  let mut first = "?"
  for ch in trimmed {
    let code = ch.to_int()
    if code >= 97 && code <= 122 {
      first = Int32::unsafe_to_char(code - 32).to_string()
    } else {
      first = ch.to_string()
    }
    break
  }
  first
}

///|
pub fn stamp_label(at : Int64, now_ms : Int64) -> String {
  let diff_min = (now_ms - at) / 60000L
  if diff_min < 1L {
    return "now"
  }
  if diff_min < 60L {
    return "\{diff_min}m"
  }
  let diff_hr = diff_min / 60L
  if diff_hr < 24L {
    return "\{diff_hr}h"
  }
  let diff_d = diff_hr / 24L
  "\{diff_d}d"
}

///|
pub fn mask_api_key(key : String) -> String {
  let trimmed = key.trim().to_owned()
  if trimmed.length() == 0 {
    return "Not connected"
  }
  if trimmed.length() < 8 {
    return "saved"
  }
  let head = trimmed[:4].to_owned()
  let tail = trimmed[trimmed.length() - 4:].to_owned()
  "\{head}…\{tail}"
}

// ---------------------------------------------------------------------------
// Chat Ordering & Reorder
// ---------------------------------------------------------------------------

///|
pub fn chat_activity(chat : Chat) -> Int64 {
  if chat.messages.length() == 0 {
    chat.created_at
  } else {
    chat.messages[chat.messages.length() - 1].at
  }
}

///|
pub fn compare_chats_sidebar(a : Chat, b : Chat) -> Int32 {
  if a.pinned != b.pinned {
    return if a.pinned { -1 } else { 1 }
  }
  if a.sort_key != b.sort_key {
    return if a.sort_key < b.sort_key { -1 } else { 1 }
  }
  let act_a = chat_activity(a)
  let act_b = chat_activity(b)
  if act_a > act_b {
    -1
  } else if act_a < act_b {
    1
  } else {
    0
  }
}

///|
pub fn sort_chats(chats : Array[Chat]) -> Array[Chat] {
  let out = chats.copy()
  out.sort_by(compare_chats_sidebar)
  out
}

///|
pub fn reorder_chat_ids(
  chats : Array[Chat],
  from_id : String,
  to_id : String,
) -> (Array[Chat], Bool) {
  if from_id == to_id {
    return (chats, false)
  }
  let mut from_chat : Chat? = None
  let mut to_chat : Chat? = None
  for c in chats {
    if c.id == from_id {
      from_chat = Some(c)
    }
    if c.id == to_id {
      to_chat = Some(c)
    }
  }
  let (fc, tc) = match (from_chat, to_chat) {
    (Some(a), Some(b)) => (a, b)
    _ => return (chats, false)
  }
  if fc.pinned != tc.pinned {
    return (chats, false)
  }
  let group = sort_chats(chats.filter(fn(c) { c.pinned == fc.pinned }))
  let mut from_idx = -1
  let mut to_idx = -1
  for i in 0..<group.length() {
    if group[i].id == from_id {
      from_idx = i
    }
    if group[i].id == to_id {
      to_idx = i
    }
  }
  if from_idx < 0 || to_idx < 0 || from_idx == to_idx {
    return (chats, false)
  }
  let next_group = group.copy()
  let moved = next_group.remove(from_idx)
  next_group.insert(to_idx, moved)
  let sort_keys : Map[String, Int32] = Map([])
  for i in 0..<next_group.length() {
    sort_keys.set(next_group[i].id, i)
  }
  let out : Array[Chat] = []
  for c in chats {
    match sort_keys.get(c.id) {
      Some(k) if c.sort_key != k => out.push({ ..c, sort_key: k, })
      _ => out.push(c)
    }
  }
  (out, true)
}

///|
pub fn next_sort_key(chats : Array[Chat], pinned : Bool) -> Int32 {
  let mut min_k = 0
  let mut found = false
  for c in chats {
    if c.pinned != pinned {
      continue
    }
    if !found || c.sort_key < min_k {
      min_k = c.sort_key
      found = true
    }
  }
  if found {
    min_k - 1
  } else {
    0
  }
}

///|
pub fn reorder_ids(
  ids : Array[String],
  from_id : String,
  to_id : String,
) -> (Array[String], Bool) {
  if from_id == to_id {
    return (ids, false)
  }
  let mut from_idx = -1
  let mut to_idx = -1
  for i in 0..<ids.length() {
    if ids[i] == from_id {
      from_idx = i
    }
    if ids[i] == to_id {
      to_idx = i
    }
  }
  if from_idx < 0 || to_idx < 0 {
    return (ids, false)
  }
  let next = ids.copy()
  let moved = next.remove(from_idx)
  next.insert(to_idx, moved)
  (next, true)
}

// ---------------------------------------------------------------------------
// Msg -> MessagePart / MessageListItem mapping (map-msg parity)
// ---------------------------------------------------------------------------

///|
#derive(Eq, Debug)
pub(all) enum MessagePart {
  ToolCallPart(tool_call_id~ : String, name~ : String, running~ : Bool)
  ReasoningPart(id~ : String, text~ : String, streaming~ : Bool)
  TextPart(text~ : String, streaming~ : Bool)
}

///|
#derive(Eq, Debug)
pub(all) enum ListItemState {
  StreamingItem
  FailedItem
  IdleItem
}

///|
#derive(Eq)
pub(all) struct MessageListItem {
  id : String
  author_id : String
  text : String
  parts : Array[MessagePart]
  at : Int64
  state : ListItemState
  kind : MsgKind
  reply : String?
}

///|
pub fn parts_from_msg(message : Msg) -> Array[MessagePart] {
  let streaming = message.state == Thinking
  let parts : Array[MessagePart] = []
  let phase = match message.phase {
    Some(p) => p.trim().to_owned()
    None => ""
  }
  if phase != "" {
    if phase.has_prefix("Running ") && phase.length() > 8 {
      let name = phase[8:].to_owned()
      parts.push(
        ToolCallPart(
          tool_call_id="phase:\{message.id}:\{name}",
          name~,
          running=true,
        ),
      )
    } else if phase.has_prefix("Ran ") && phase.length() > 4 {
      let name = phase[4:].to_owned()
      parts.push(
        ToolCallPart(
          tool_call_id="phase:\{message.id}:\{name}",
          name~,
          running=false,
        ),
      )
    } else {
      parts.push(
        ReasoningPart(id="phase:\{message.id}", text=phase, streaming~),
      )
    }
  } else if streaming && message.text.length() == 0 {
    parts.push(
      ReasoningPart(
        id="phase:\{message.id}",
        text="Thinking…",
        streaming=true,
      ),
    )
  }
  if message.text.length() > 0 {
    parts.push(TextPart(text=message.text, streaming~))
  } else if !streaming && parts.length() == 0 {
    parts.push(TextPart(text="", streaming=false))
  }
  parts
}

///|
pub fn map_msg(message : Msg) -> MessageListItem {
  let state = match message.state {
    Thinking => StreamingItem
    Failed => FailedItem
    Complete => IdleItem
  }
  {
    id: message.id,
    author_id: message.author,
    text: message.text,
    parts: parts_from_msg(message),
    at: message.at,
    state,
    kind: message.kind,
    reply: message.reply,
  }
}
