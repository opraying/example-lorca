///|
/// TEA message & model definitions, initialization, windowing, and query helpers.

///|
pub const WINDOW_PAGE : Int32 = 40

///|
pub const WINDOW_MAX : Int32 = 120

///|
pub(all) enum LorcaMsg {
  // Navigation & selection
  SelectChat(String)
  SelectSettings(SettingsPane)
  SelectMarketplace
  BackToLastChat
  SetQuery(String)
  ToggleSidebar
  ToggleInspector
  SetShowsInspector(Bool)
  SetAppearance(AppearancePref)
  SetSendOnReturn(Bool)
  SetShowTimestamps(Bool)
  SetCliPort(String)
  SetRelayUrl(String)
  SetDeviceId(String)
  ResetOnboarding
  FinishOnboarding(String)
  ResetDemo
  // Chats & messages
  NewChat(String?)
  NewGroup
  TogglePin(String)
  RenameChat(String, String)
  BeginRenameChat(String)
  SetRenameDraftTitle(String)
  CommitRenameChat
  SetChatDescription(String, String)
  SetChatUnread(String, Int32)
  RemoveChat(String)
  ReorderChats(String, String)
  ReorderChatBots(String, String, String)
  SetDraft(String)
  SendMessage(String)
  StopReply(String)
  RemoveMessage(String)
  CopyMessage(String)
  ExportMessage(String)
  ExportCurrentChat
  LoadOlderWindow
  LoadNewerWindow
  FocusMessage(String)
  OpenMsgMenu(String?)
  // Bots & routines
  SetBotDraftName(String)
  SetBotDraftDesc(String)
  SetBotDraftProvider(String)
  AddBot
  ToggleRoutine(String)
  RunRoutine(String)
  // Plugins & marketplace
  TogglePlugin(String)
  SignInPlugin(String)
  InstallCatalog(String)
  ToggleExpandPlugin(String)
  // Providers
  ToggleProvider(String)
  SetProviderKeyDraft(String, String)
  SetProviderKey(String, String)
  // Auto-review & rules
  SetAutoReview(Bool)
  SetRuleDraft(String)
  AddRule
  CycleRule(String)
  RemoveRule(String)
  // Overlays & palette
  OpenDialog(DialogKind?)
  TogglePalette
  SetPaletteOpen(Bool)
  SetPaletteQuery(String)
  SetNotice(String)
  ClearNotice
  Noop
}

///|
pub struct LorcaModel {
  mut prefs : Prefs
  mut bots : Array[Bot]
  mut devices : Array[Device]
  mut providers : Array[Provider]
  keys : Map[String, String]
  provider_key_drafts : Map[String, String]
  mut plugins : Array[Plugin]
  mut rules : Array[Rule]
  mut routines : Array[Routine]
  mut chats : Array[Chat]
  mut auto_review : Bool
  mut device_id : String
  // Screen / transient state
  mut selection : Selection
  mut last_chat_id : String
  mut query : String
  mut draft : String
  mut palette_open : Bool
  mut palette_query : String
  mut dialog : DialogKind?
  mut bot_draft_name : String
  mut bot_draft_desc : String
  mut bot_draft_provider : String
  mut rule_draft : String
  mut rename_draft_id : String
  mut rename_draft_title : String
  mut expanded_plugin : String?
  mut notice : String
  mut stop_request_id : String
  mut active_menu_msg_id : String?
  mut window_chat_id : String
  mut window_start : Int32
  mut window_end : Int32
  mut focus_message_id : String?
  mut clock_ms : Int64
  ids : IdGen
  storage : LorcaStorage
  history : AgentHistoryStore?
  theme : @theme.ThemeController
  settings_sidebar : @state.SidebarShellState
  appearance_sig : @view.Signal[String]
  language_sig : @view.Signal[String]
  onboarding_name_draft : Ref[String]
}

///|
pub fn build_settings_sidebar_state(
  active : SettingsPane,
) -> @state.SidebarShellState {
  let items : Array[@state.SidebarItem] = settings_panes().map(fn(p) {
    @state.SidebarItem::new(pane_id(p), pane_title(p))
  })
  @state.SidebarShellState::new(
    [
      @state.SidebarSection::new(
        "settings",
        "Settings",
        items,
        collapsible=false,
      ),
    ],
    selected_id=pane_id(active),
    style=Inset,
    width=210.0,
    min_width=180.0,
    max_width=260.0,
  )
}

///|
fn sync_window_for_chat(model : LorcaModel, chat_id : String) -> Unit {
  if model.window_chat_id == chat_id {
    return
  }
  model.window_chat_id = chat_id
  model.focus_message_id = None
  for c in model.chats {
    if c.id == chat_id {
      let len = c.messages.length()
      let count = if len < WINDOW_PAGE { len } else { WINDOW_PAGE }
      model.window_start = len - count
      model.window_end = len
      return
    }
  }
  model.window_start = 0
  model.window_end = 0
}

///|
pub fn initial_lorca_model(
  storage~ : LorcaStorage = LorcaStorage::new(),
  history~ : AgentHistoryStore? = None,
  now_ms~ : Int64 = DEFAULT_SEED_TIME_MS,
) -> LorcaModel {
  let ids = IdGen::new()
  let seed = initial_snapshot(at=now_ms, ids~)
  let boot = match storage.load_snapshot() {
    Some(loaded) => loaded
    None => seed
  }
  let sel = decode_selection(boot.prefs.selection, boot.chats)
  let last_chat_id = match sel {
    ChatSel(id) => id
    _ => if boot.chats.length() > 0 { boot.chats[0].id } else { "" }
  }
  let theme_scheme : @theme.ColorScheme = match boot.prefs.appearance {
    SystemPref => @theme.ColorScheme::System
    LightPref => @theme.ColorScheme::Light
    DarkPref => @theme.ColorScheme::Dark
  }
  let resolved_hist = match history {
    Some(h) => Some(h)
    None =>
      match AgentHistoryStore::open() {
        Ok(h) => Some(h)
        Err(_) => None
      }
  }
  let active_pane = match sel {
    SettingsSel(p) => p
    _ => General
  }
  let m : LorcaModel = {
    prefs: boot.prefs,
    bots: boot.bots,
    devices: boot.devices,
    providers: boot.providers,
    keys: boot.keys,
    provider_key_drafts: Map([]),
    plugins: boot.plugins,
    rules: boot.rules,
    routines: boot.routines,
    chats: boot.chats,
    auto_review: boot.auto_review,
    device_id: boot.device_id,
    selection: sel,
    last_chat_id,
    query: "",
    draft: "",
    palette_open: false,
    palette_query: "",
    dialog: None,
    bot_draft_name: "",
    bot_draft_desc: "",
    bot_draft_provider: "deepseek",
    rule_draft: "",
    rename_draft_id: "",
    rename_draft_title: "",
    expanded_plugin: None,
    notice: "",
    stop_request_id: "",
    active_menu_msg_id: None,
    window_chat_id: "",
    window_start: 0,
    window_end: 0,
    focus_message_id: None,
    clock_ms: now_ms,
    ids,
    storage,
    history: resolved_hist,
    theme: @theme.ThemeController::new(scheme=theme_scheme, family=Apple),
    settings_sidebar: build_settings_sidebar_state(active_pane),
    appearance_sig: @view.Signal::new(boot.prefs.appearance.to_str()),
    language_sig: @view.Signal::new("en"),
    onboarding_name_draft: { val: "", },
  }
  if last_chat_id != "" {
    sync_window_for_chat(m, last_chat_id)
  }
  m
}

///|
pub fn LorcaModel::snapshot(self : LorcaModel) -> Snapshot {
  {
    version: 1,
    prefs: { ..self.prefs, selection: encode_selection(self.selection), },
    bots: self.bots,
    devices: self.devices,
    providers: self.providers,
    keys: self.keys,
    plugins: self.plugins,
    rules: self.rules,
    routines: self.routines,
    chats: self.chats,
    auto_review: self.auto_review,
    device_id: self.device_id,
  }
}

///|
fn persist(model : LorcaModel) -> Unit {
  ignore(model.storage.save_snapshot(model.snapshot()))
}

///|
pub fn LorcaModel::find_chat(self : LorcaModel, id : String) -> Chat? {
  for c in self.chats {
    if c.id == id {
      return Some(c)
    }
  }
  None
}

///|
pub fn LorcaModel::find_bot(self : LorcaModel, id : String) -> Bot? {
  for b in self.bots {
    if b.id == id {
      return Some(b)
    }
  }
  None
}

///|
pub fn LorcaModel::selected_chat(self : LorcaModel) -> Chat? {
  match self.selection {
    ChatSel(id) => self.find_chat(id)
    _ => None
  }
}

///|
pub fn LorcaModel::ordered_chats(self : LorcaModel) -> Array[Chat] {
  let needle = self.query.trim().to_owned().to_lower()
  let filtered = self.chats.filter(fn(c) {
    if needle == "" {
      return true
    }
    chat_title(c, self.bots).to_lower().contains(needle) ||
    chat_preview(c).to_lower().contains(needle)
  })
  sort_chats(filtered)
}

///|
pub fn LorcaModel::here_device(self : LorcaModel) -> Device? {
  for d in self.devices {
    if d.here {
      return Some(d)
    }
  }
  None
}

///|
fn patch_chat(model : LorcaModel, id : String, f : (Chat) -> Chat) -> Unit {
  let out : Array[Chat] = []
  let mut changed = false
  for c in model.chats {
    if c.id == id {
      let next = f(c)
      out.push(next)
      if next != c {
        changed = true
      }
    } else {
      out.push(c)
    }
  }
  if changed {
    model.chats = out
  }
}

///|
fn select_internal(model : LorcaModel, next : Selection) -> Unit {
  if model.selection != next {
    model.selection = next
  }
  model.active_menu_msg_id = None
  match next {
    ChatSel(id) => {
      model.last_chat_id = id
      patch_chat(model, id, fn(c) {
        if c.unread == 0 {
          c
        } else {
          { ..c, unread: 0, }
        }
      })
      sync_window_for_chat(model, id)
    }
    SettingsSel(pane) => {
      if model.prefs.sidebar_collapsed {
        model.prefs = { ..model.prefs, sidebar_collapsed: false, }
      }
      ignore(model.settings_sidebar.select(pane_id(pane)))
    }
    MarketplaceSel => ()
  }
}

///|
fn open_or_create_dm(model : LorcaModel, bot_id : String?) -> Unit {
  let target_id = match bot_id {
    Some(id) => id
    None => if model.bots.length() > 0 { model.bots[0].id } else { return }
  }
  let mut found_bot : Bot? = None
  for b in model.bots {
    if b.id == target_id {
      found_bot = Some(b)
      break
    }
  }
  let bot = match found_bot {
    Some(b) => b
    None => return
  }
  for c in model.chats {
    if c.kind == Dm && c.bot_ids.length() == 1 && c.bot_ids[0] == bot.id {
      select_internal(model, ChatSel(c.id))
      return
    }
  }
  model.clock_ms = model.clock_ms + 1L
  let chat : Chat = {
    id: model.ids.next("chat"),
    kind: Dm,
    title: "",
    description: "",
    bot_ids: [bot.id],
    pinned: false,
    sort_key: next_sort_key(model.chats, false),
    unread: 0,
    created_at: model.clock_ms,
    messages: [],
  }
  let next_chats : Array[Chat] = [chat]
  for c in model.chats {
    next_chats.push(c)
  }
  model.chats = next_chats
  select_internal(model, ChatSel(chat.id))
}

///|
fn ensure_dm_for_bot(model : LorcaModel, bot_id : String) -> String? {
  for c in model.chats {
    if c.kind == Dm && c.bot_ids.length() == 1 && c.bot_ids[0] == bot_id {
      return Some(c.id)
    }
  }
  match model.find_bot(bot_id) {
    None => None
    Some(_) => {
      model.clock_ms = model.clock_ms + 1L
      let chat : Chat = {
        id: model.ids.next("chat"),
        kind: Dm,
        title: "",
        description: "",
        bot_ids: [bot_id],
        pinned: false,
        sort_key: next_sort_key(model.chats, false),
        unread: 0,
        created_at: model.clock_ms,
        messages: [],
      }
      let next_chats : Array[Chat] = [chat]
      for c in model.chats {
        next_chats.push(c)
      }
      model.chats = next_chats
      Some(chat.id)
    }
  }
}
