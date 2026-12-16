///|
/// Reply/handoff send dispatch and main `update_lorca` TEA reducer.

///|
fn handle_send(model : LorcaModel, raw_text : String) -> Unit {
  let body = raw_text.trim().to_owned()
  if body.length() == 0 {
    return
  }
  let chat = match model.selected_chat() {
    Some(c) => c
    None => return
  }
  model.clock_ms = model.clock_ms + 10L
  let user_msg : Msg = {
    id: model.ids.next("msg"),
    author: "you",
    kind: TextKind,
    text: body,
    at: model.clock_ms,
    state: Complete,
    phase: None,
    reply: None,
  }
  let thinker_id = if chat.bot_ids.length() > 0 {
    Some(chat.bot_ids[0])
  } else {
    None
  }
  match thinker_id {
    None => {
      patch_chat(model, chat.id, fn(live) {
        let msgs = live.messages.copy()
        msgs.push(user_msg)
        { ..live, messages: msgs, }
      })
      model.draft = ""
      persist(model)
    }
    Some(bot_id) => {
      let bot = match model.find_bot(bot_id) {
        Some(b) => b
        None => return
      }
      let pending_id = model.ids.next("msg")
      let pending_msg : Msg = {
        id: pending_id,
        author: bot_id,
        kind: TextKind,
        text: "",
        at: model.clock_ms + 1L,
        state: Thinking,
        phase: Some("Thinking"),
        reply: None,
      }
      patch_chat(model, chat.id, fn(live) {
        let msgs = live.messages.copy()
        msgs.push(user_msg)
        msgs.push(pending_msg)
        { ..live, messages: msgs, }
      })
      model.draft = ""
      // Expand window to live end
      let live_len = match model.find_chat(chat.id) {
        Some(c) => c.messages.length()
        None => 0
      }
      let win_count = if live_len < WINDOW_PAGE {
        live_len
      } else {
        WINDOW_PAGE
      }
      model.window_start = live_len - win_count
      model.window_end = live_len

      // Execute reply pipeline unless already stopped
      if model.stop_request_id == pending_id {
        patch_chat(model, chat.id, fn(live) {
          let msgs = live.messages.map(fn(m) {
            if m.id == pending_id {
              { ..m, state: Failed, phase: None, }
            } else {
              m
            }
          })
          { ..live, messages: msgs, }
        })
        persist(model)
        return
      }

      let res = execute_bot_reply(
        chat,
        bot,
        body,
        model.bots,
        model.devices,
        model.keys,
        model.plugins,
        model.rules,
        model.auto_review,
        model.storage.sandbox,
        model.storage.mounted,
        model.history,
      )
      model.clock_ms = model.clock_ms + 5L
      patch_chat(model, chat.id, fn(live) {
        let msgs = live.messages.map(fn(m) {
          if m.id == pending_id {
            {
              ..m,
              state: res.state,
              text: res.text,
              phase: None,
              at: model.clock_ms,
            }
          } else {
            m
          }
        })
        { ..live, messages: msgs, }
      })

      // Handle bot-to-bot handoff if triggered
      match res.handoff {
        Some((target_bot_id, brief)) => {
          model.clock_ms = model.clock_ms + 2L
          let handoff_note : Msg = {
            id: model.ids.next("msg"),
            author: bot.id,
            kind: HandoffKind,
            text: brief,
            at: model.clock_ms,
            state: Complete,
            phase: None,
            reply: None,
          }
          patch_chat(model, chat.id, fn(live) {
            let msgs = live.messages.copy()
            msgs.push(handoff_note)
            { ..live, messages: msgs, }
          })
          match ensure_dm_for_bot(model, target_bot_id) {
            Some(target_chat_id) => {
              let target_msg : Msg = {
                id: model.ids.next("msg"),
                author: bot.id,
                kind: HandoffKind,
                text: brief,
                at: model.clock_ms,
                state: Complete,
                phase: None,
                reply: None,
              }
              patch_chat(model, target_chat_id, fn(live) {
                let msgs = live.messages.copy()
                msgs.push(target_msg)
                { ..live, messages: msgs, unread: live.unread + 1, }
              })
            }
            None => ()
          }
        }
        None => ()
      }
      persist(model)
    }
  }
}

///|
pub fn apply_lorca_msg(msg : LorcaMsg, model : LorcaModel) -> LorcaModel {
  match msg {
    SelectChat(id) => {
      select_internal(model, ChatSel(id))
      persist(model)
    }
    SelectSettings(pane) => {
      select_internal(model, SettingsSel(pane))
      persist(model)
    }
    SelectMarketplace => {
      select_internal(model, MarketplaceSel)
      persist(model)
    }
    BackToLastChat => {
      let target = if model.last_chat_id != "" {
        ChatSel(model.last_chat_id)
      } else if model.chats.length() > 0 {
        ChatSel(model.chats[0].id)
      } else {
        MarketplaceSel
      }
      select_internal(model, target)
      persist(model)
    }
    SetQuery(q) => model.query = q
    ToggleSidebar => {
      model.prefs = {
        ..model.prefs,
        sidebar_collapsed: !model.prefs.sidebar_collapsed,
      }
      persist(model)
    }
    ToggleInspector => {
      model.prefs = {
        ..model.prefs,
        shows_inspector: !model.prefs.shows_inspector,
      }
      persist(model)
    }
    SetShowsInspector(v) => {
      model.prefs = { ..model.prefs, shows_inspector: v, }
      persist(model)
    }
    SetAppearance(app_pref) => {
      model.prefs = { ..model.prefs, appearance: app_pref, }
      let sc : @theme.ColorScheme = match app_pref {
        SystemPref => @theme.ColorScheme::System
        LightPref => @theme.ColorScheme::Light
        DarkPref => @theme.ColorScheme::Dark
      }
      model.theme.set_scheme(sc)
      persist(model)
    }
    SetSendOnReturn(v) => {
      model.prefs = { ..model.prefs, send_on_return: v, }
      persist(model)
    }
    SetShowTimestamps(v) => {
      model.prefs = { ..model.prefs, show_timestamps: v, }
      persist(model)
    }
    SetCliPort(raw) => {
      let parsed = @string.parse_int(raw.trim()) catch { _ => 0 }
      if parsed > 0 && parsed <= 65535 {
        model.prefs = { ..model.prefs, cli_port: parsed, }
        persist(model)
      }
    }
    SetRelayUrl(url) => {
      model.prefs = { ..model.prefs, relay_url: url, }
      persist(model)
    }
    SetDeviceId(id) => {
      model.device_id = id
      persist(model)
    }
    ResetOnboarding => {
      model.prefs = { ..model.prefs, had_identity: false, }
      persist(model)
    }
    FinishOnboarding(name) => {
      model.prefs = { ..model.prefs, had_identity: true, }
      let trimmed = name.trim().to_owned()
      if trimmed != "" {
        model.devices = model.devices.map(fn(d) {
          if d.here {
            { ..d, name: trimmed, }
          } else {
            d
          }
        })
      }
      if model.chats.length() > 0 {
        select_internal(model, ChatSel(model.chats[0].id))
      } else {
        select_internal(model, MarketplaceSel)
      }
      persist(model)
    }
    ResetDemo => {
      let fresh = initial_snapshot(at=model.clock_ms, ids=model.ids)
      model.prefs = fresh.prefs
      model.bots = fresh.bots
      model.devices = fresh.devices
      model.providers = fresh.providers
      model.plugins = fresh.plugins
      model.rules = fresh.rules
      model.routines = fresh.routines
      model.chats = fresh.chats
      model.auto_review = fresh.auto_review
      model.device_id = fresh.device_id
      model.draft = ""
      model.notice = "Restored the demo workspace."
      select_internal(model, ChatSel("chat-relay"))
      persist(model)
    }
    NewChat(bot_id) => {
      open_or_create_dm(model, bot_id)
      persist(model)
    }
    NewGroup => {
      model.clock_ms = model.clock_ms + 1L
      let bot_ids : Array[String] = []
      let max_take = if model.bots.length() < 3 {
        model.bots.length()
      } else {
        3
      }
      for i in 0..<max_take {
        bot_ids.push(model.bots[i].id)
      }
      let chat : Chat = {
        id: model.ids.next("chat"),
        kind: Group,
        title: "New room",
        description: "",
        bot_ids,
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
      persist(model)
    }
    TogglePin(id) => {
      let target = match model.find_chat(id) {
        Some(c) => c
        None => return model
      }
      let pinned = !target.pinned
      let sk = next_sort_key(model.chats, pinned)
      patch_chat(model, id, fn(c) { { ..c, pinned, sort_key: sk, } })
      persist(model)
    }
    RenameChat(id, title) => {
      patch_chat(model, id, fn(c) { { ..c, title, } })
      persist(model)
    }
    BeginRenameChat(id) =>
      match model.find_chat(id) {
        Some(c) => {
          model.rename_draft_id = id
          model.rename_draft_title = c.title
          model.dialog = Some(RenameDialog)
        }
        None => ()
      }
    SetRenameDraftTitle(t) => model.rename_draft_title = t
    CommitRenameChat => {
      let title = model.rename_draft_title.trim().to_owned()
      if model.rename_draft_id != "" && title != "" {
        patch_chat(model, model.rename_draft_id, fn(c) { { ..c, title, } })
      }
      model.dialog = None
      persist(model)
    }
    SetChatDescription(id, desc) => {
      patch_chat(model, id, fn(c) { { ..c, description: desc, } })
      persist(model)
    }
    SetChatUnread(id, unread) => {
      let u = if unread < 0 { 0 } else { unread }
      patch_chat(model, id, fn(c) { { ..c, unread: u, } })
      persist(model)
    }
    RemoveChat(id) => {
      let remaining = model.chats.filter(fn(c) { c.id != id })
      model.chats = remaining
      match model.selection {
        ChatSel(cur_id) if cur_id == id =>
          if remaining.length() > 0 {
            select_internal(model, ChatSel(remaining[0].id))
          } else {
            select_internal(model, MarketplaceSel)
          }
        _ => ()
      }
      model.dialog = None
      persist(model)
    }
    ReorderChats(from_id, to_id) => {
      let (next, changed) = reorder_chat_ids(model.chats, from_id, to_id)
      if changed {
        model.chats = next
        persist(model)
      }
    }
    ReorderChatBots(chat_id, from_id, to_id) => {
      patch_chat(model, chat_id, fn(c) {
        let (next_ids, changed) = reorder_ids(c.bot_ids, from_id, to_id)
        if changed {
          { ..c, bot_ids: next_ids, }
        } else {
          c
        }
      })
      persist(model)
    }
    SetDraft(text) => model.draft = text
    SendMessage(text) => handle_send(model, text)
    StopReply(msg_id) => {
      model.stop_request_id = msg_id
      match model.selected_chat() {
        Some(chat) =>
          patch_chat(model, chat.id, fn(live) {
            let msgs = live.messages.map(fn(m) {
              if m.id == msg_id && m.state == Thinking {
                { ..m, state: Failed, phase: None, }
              } else {
                m
              }
            })
            { ..live, messages: msgs, }
          })
        None => ()
      }
      persist(model)
    }
    RemoveMessage(msg_id) =>
      match model.selected_chat() {
        Some(chat) => {
          for m in chat.messages {
            if m.id == msg_id && m.state == Thinking {
              model.stop_request_id = msg_id
              break
            }
          }
          patch_chat(model, chat.id, fn(live) {
            {
              ..live,
              messages: live.messages.filter(fn(m) { m.id != msg_id }),
            }
          })
          model.active_menu_msg_id = None
          persist(model)
        }
        None => ()
      }
    CopyMessage(msg_id) =>
      match model.selected_chat() {
        Some(chat) => {
          for m in chat.messages {
            if m.id == msg_id && m.text.length() > 0 {
              @caps_bundle.clipboard_write_text(m.text)
              model.notice = "Copied."
              break
            }
          }
          model.active_menu_msg_id = None
        }
        None => ()
      }
    ExportMessage(msg_id) =>
      match model.selected_chat() {
        Some(chat) => {
          for m in chat.messages {
            if m.id == msg_id && m.text.length() > 0 {
              let spec : @desktop_io.SaveFileDialogSpec = {
                title: "Export Message",
                default_path: None,
                default_name: Some("message.txt"),
                button_label: Some("Export"),
                filters: [{ name: "Text", extensions: ["txt"], }],
              }
              match @caps_bundle.dialog_save_file(spec) {
                Ok(Some(path)) => {
                  model.storage.sandbox.write_text(path, m.text) catch {
                    _ => ()
                  }
                  model.notice = "Exported to \{path}."
                }
                _ => model.notice = "Choose where to save the export."
              }
              break
            }
          }
          model.active_menu_msg_id = None
        }
        None => ()
      }
    ExportCurrentChat => {
      let spec : @desktop_io.SaveFileDialogSpec = {
        title: "Export Chat",
        default_path: None,
        default_name: Some("lorca-chat.txt"),
        button_label: Some("Export"),
        filters: [
          { name: "Text", extensions: ["txt"], },
          { name: "Markdown", extensions: ["md"], },
        ],
      }
      ignore(@caps_bundle.dialog_save_file(spec))
      model.notice = "Export dialog requested."
    }
    LoadOlderWindow =>
      match model.selected_chat() {
        Some(chat) => {
          let total = chat.messages.length()
          if model.window_start > 0 {
            let next_start = (model.window_start - WINDOW_PAGE).max(0)
            let next_end = if model.window_end - next_start > WINDOW_MAX {
              next_start + WINDOW_MAX
            } else {
              model.window_end
            }
            model.window_start = next_start
            model.window_end = next_end.min(total)
          }
        }
        None => ()
      }
    LoadNewerWindow =>
      match model.selected_chat() {
        Some(chat) => {
          let total = chat.messages.length()
          if model.window_end < total {
            let next_end = (model.window_end + WINDOW_PAGE).min(total)
            let next_start = if next_end - model.window_start > WINDOW_MAX {
              next_end - WINDOW_MAX
            } else {
              model.window_start
            }
            model.window_start = next_start.max(0)
            model.window_end = next_end
          }
        }
        None => ()
      }
    FocusMessage(msg_id) =>
      match model.selected_chat() {
        Some(chat) => {
          let total = chat.messages.length()
          let mut found = -1
          for i in 0..<total {
            if chat.messages[i].id == msg_id {
              found = i
              break
            }
          }
          if found >= 0 {
            let half = WINDOW_PAGE / 2
            let start = (found - half).max(0)
            let end = (start + WINDOW_MAX).min(total)
            model.window_start = start
            model.window_end = end
            model.focus_message_id = Some(msg_id)
          }
        }
        None => ()
      }
    OpenMsgMenu(id) => model.active_menu_msg_id = id
    SetBotDraftName(v) => model.bot_draft_name = v
    SetBotDraftDesc(v) => model.bot_draft_desc = v
    SetBotDraftProvider(v) => model.bot_draft_provider = v
    AddBot => {
      let name = model.bot_draft_name.trim().to_owned()
      if name == "" {
        return model
      }
      let desc = model.bot_draft_desc.trim().to_owned()
      let bot : Bot = {
        id: model.ids.next("bot"),
        name,
        description: if desc == "" {
          "A new bot."
        } else {
          desc
        },
        accent: Purple,
        provider: model.bot_draft_provider,
        runner: model.device_id,
      }
      let next_bots = model.bots.copy()
      next_bots.push(bot)
      model.bots = next_bots
      model.bot_draft_name = ""
      model.bot_draft_desc = ""
      model.bot_draft_provider = "deepseek"
      model.dialog = None
      open_or_create_dm(model, Some(bot.id))
      persist(model)
    }
    ToggleRoutine(id) => {
      model.routines = model.routines.map(fn(r) {
        if r.id == id {
          { ..r, enabled: !r.enabled, }
        } else {
          r
        }
      })
      persist(model)
    }
    RunRoutine(id) => {
      let mut found : Routine? = None
      for r in model.routines {
        if r.id == id {
          found = Some(r)
          break
        }
      }
      match found {
        None => ()
        Some(rt) => {
          model.routines = model.routines.map(fn(r) {
            if r.id == id {
              { ..r, outcome: "sent", }
            } else {
              r
            }
          })
          model.clock_ms = model.clock_ms + 1L
          let m : Msg = {
            id: model.ids.next("msg"),
            author: rt.bot_id,
            kind: TextKind,
            text: "\{rt.name}: \{rt.prompt}",
            at: model.clock_ms,
            state: Complete,
            phase: None,
            reply: None,
          }
          for c in model.chats {
            if c.bot_ids.contains(rt.bot_id) {
              patch_chat(model, c.id, fn(live) {
                let msgs = live.messages.copy()
                msgs.push(m)
                { ..live, messages: msgs, }
              })
              break
            }
          }
          model.notice = "\{rt.name} ran."
          persist(model)
        }
      }
    }
    TogglePlugin(id) => {
      model.plugins = model.plugins.map(fn(p) {
        if p.id != id {
          return p
        }
        let enabled = !p.enabled
        let state = if enabled {
          if p.state == PluginOff {
            PluginReady
          } else {
            p.state
          }
        } else {
          PluginOff
        }
        let detail = if enabled {
          if p.state == PluginNeedsAuth {
            "Sign in"
          } else {
            "Ready"
          }
        } else {
          "Off"
        }
        { ..p, enabled, state, detail, }
      })
      persist(model)
    }
    SignInPlugin(id) => {
      let mut name = "Plugin"
      for p in model.plugins {
        if p.id == id {
          name = p.name
          break
        }
      }
      model.plugins = model.plugins.map(fn(p) {
        if p.id == id {
          { ..p, state: PluginReady, detail: "Ready", enabled: true, }
        } else {
          p
        }
      })
      model.notice = "\{name} is signed in on this Mac."
      persist(model)
    }
    InstallCatalog(id) => {
      if model.plugins.any(fn(p) { p.id == id }) {
        model.notice = "Already installed."
        return model
      }
      for item in catalog_items() {
        if item.id == id {
          let installed : Plugin = {
            id: item.id,
            name: item.name,
            description: item.blurb,
            state: PluginNeedsAuth,
            detail: "Sign in",
            enabled: true,
            tools: [],
          }
          let next_plugins = model.plugins.copy()
          next_plugins.push(installed)
          model.plugins = next_plugins
          model.notice = "Installed \{item.name}."
          persist(model)
          break
        }
      }
    }
    ToggleExpandPlugin(id) =>
      model.expanded_plugin = if model.expanded_plugin == Some(id) {
        None
      } else {
        Some(id)
      }
    ToggleProvider(kind) => {
      model.providers = model.providers.map(fn(p) {
        if p.kind != kind {
          return p
        }
        let connected = !p.connected
        let detail = if connected {
          if p.detail == "Not connected" {
            "connected"
          } else {
            p.detail
          }
        } else {
          "Not connected"
        }
        { ..p, connected, detail, }
      })
      persist(model)
    }
    SetProviderKeyDraft(kind, key) => model.provider_key_drafts.set(kind, key)
    SetProviderKey(kind, key) => {
      let value = key.trim().to_owned()
      model.keys.set(kind, value)
      model.provider_key_drafts.set(kind, "")
      model.providers = model.providers.map(fn(p) {
        if p.kind == kind {
          { ..p, connected: value.length() > 0, detail: mask_api_key(value), }
        } else {
          p
        }
      })
      persist(model)
    }
    SetAutoReview(v) => {
      model.auto_review = v
      persist(model)
    }
    SetRuleDraft(v) => model.rule_draft = v
    AddRule => {
      let text = model.rule_draft.trim().to_owned()
      if text != "" {
        let next = model.rules.copy()
        next.push({ id: model.ids.next("ar"), text, behavior: Ask, tool: "", })
        model.rules = next
        model.rule_draft = ""
      }
      model.dialog = None
      persist(model)
    }
    CycleRule(id) => {
      model.rules = model.rules.map(fn(r) {
        if r.id == id {
          { ..r, behavior: r.behavior.next(), }
        } else {
          r
        }
      })
      persist(model)
    }
    RemoveRule(id) => {
      model.rules = model.rules.filter(fn(r) { r.id != id })
      persist(model)
    }
    OpenDialog(d) => model.dialog = d
    TogglePalette => model.palette_open = !model.palette_open
    SetPaletteOpen(open) => {
      model.palette_open = open
      if !open {
        model.palette_query = ""
      }
    }
    SetPaletteQuery(q) => model.palette_query = q
    SetNotice(text) => model.notice = text
    ClearNotice => model.notice = ""
    Noop => ()
  }
  model
}

///|
pub fn update_lorca(
  ctx : @effect_ui.UpdateCtx[Unit, LorcaModel, LorcaMsg, @effect_ui.NoEnv],
  msg : LorcaMsg,
) -> @effect_ui.UpdateStep[LorcaModel, LorcaMsg, @effect_ui.NoEnv] {
  ctx.set(apply_lorca_msg(msg, ctx.model()))
}
