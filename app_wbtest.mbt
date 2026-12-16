///|
/// Comprehensive dual-target (`native+js`) whitebox tests for `example-lorca`,
/// porting coverage from `example-lorca/test/*.test.ts`.

///|
fn make_test_chat(
  id : String,
  pinned~ : Bool = false,
  sort_key~ : Int32 = 0,
  created_at~ : Int64 = 0L,
  messages~ : Array[Msg] = [],
) -> Chat {
  {
    id,
    kind: Dm,
    title: id,
    description: "",
    bot_ids: [],
    pinned,
    sort_key,
    unread: 0,
    created_at,
    messages,
  }
}

///|
test "chat-order: sort_chats, reorder_chat_ids, pin boundary, next_sort_key, reorder_ids" {
  let rows = sort_chats([
    make_test_chat("a", pinned=false, sort_key=1, created_at=100L),
    make_test_chat("b", pinned=true, sort_key=5, created_at=1L),
    make_test_chat("c", pinned=false, sort_key=0, created_at=50L),
    make_test_chat("d", pinned=false, sort_key=0, created_at=1L, messages=[
      {
        id: "m",
        author: "you",
        kind: TextKind,
        text: "hi",
        at: 200L,
        state: Complete,
        phase: None,
        reply: None,
      },
    ]),
  ])
  assert_eq(rows.map(fn(r) { r.id }), ["b", "d", "c", "a"])

  let start = [
    make_test_chat("p", pinned=true, sort_key=0),
    make_test_chat("a", sort_key=0, created_at=3L),
    make_test_chat("b", sort_key=1, created_at=2L),
    make_test_chat("c", sort_key=2, created_at=1L),
  ]
  let (next, changed) = reorder_chat_ids(start, "c", "a")
  assert_true(changed)
  let unpinned = sort_chats(next.filter(fn(r) { !r.pinned }))
  assert_eq(unpinned.map(fn(r) { r.id }), ["c", "a", "b"])
  assert_eq(unpinned.map(fn(r) { r.sort_key }), [0, 1, 2])
  assert_eq(next[0].sort_key, 0)

  let (_, cross_changed) = reorder_chat_ids(
    [
      make_test_chat("p", pinned=true, sort_key=0),
      make_test_chat("a", sort_key=0),
    ],
    "a",
    "p",
  )
  assert_false(cross_changed)

  assert_eq(
    next_sort_key(
      [make_test_chat("a", sort_key=-2), make_test_chat("b", sort_key=0)],
      false,
    ),
    -3,
  )
  assert_eq(
    next_sort_key(
      [make_test_chat("a", sort_key=-2), make_test_chat("b", sort_key=0)],
      true,
    ),
    0,
  )

  let (reordered_bots, bot_changed) = reorder_ids(
    ["bot-nova", "bot-patch", "bot-scout"],
    "bot-scout",
    "bot-nova",
  )
  assert_true(bot_changed)
  assert_eq(reordered_bots, ["bot-scout", "bot-nova", "bot-patch"])
  let (_, same_bot) = reorder_ids(
    ["bot-nova", "bot-patch"],
    "bot-nova",
    "bot-nova",
  )
  assert_false(same_bot)
}

///|
test "lorca-render & map-msg: code_lines, plain, parts_from_msg, map_msg, revive_snapshot" {
  let rows = code_lines("before\n```ts\nconst a = 1;\n```\nafter")
  assert_eq(rows, [
    { text: "before", mono: false, },
    { text: "const a = 1;", mono: true, },
    { text: "after", mono: false, },
  ])
  assert_eq(code_lines("here\n```\npartial"), [
    { text: "here", mono: false, },
    { text: "partial", mono: true, },
  ])
  assert_eq(code_lines(""), [{ text: "", mono: false, }])
  assert_eq(plain("**bold** and `code`\nsecond"), "bold and code")

  let p_done = parts_from_msg({
    id: "1",
    author: "bot",
    kind: TextKind,
    text: "hi",
    at: 1L,
    state: Complete,
    phase: None,
    reply: None,
  })
  assert_eq(p_done, [TextPart(text="hi", streaming=false)])

  let p_run = parts_from_msg({
    id: "1",
    author: "bot",
    kind: TextKind,
    text: "",
    at: 1L,
    state: Thinking,
    phase: Some("Running read_text_file"),
    reply: None,
  })
  assert_eq(p_run, [
    ToolCallPart(
      tool_call_id="phase:1:read_text_file",
      name="read_text_file",
      running=true,
    ),
  ])

  let p_reason = parts_from_msg({
    id: "1",
    author: "bot",
    kind: TextKind,
    text: "",
    at: 1L,
    state: Thinking,
    phase: Some("Thinking"),
    reply: None,
  })
  assert_eq(p_reason, [
    ReasoningPart(id="phase:1", text="Thinking", streaming=true),
  ])

  let mapped = map_msg({
    id: "1",
    author: "bot",
    kind: TextKind,
    text: "Hello",
    at: 1L,
    state: Thinking,
    phase: Some("Ran read_text_file"),
    reply: None,
  })
  assert_eq(mapped.state, StreamingItem)
  assert_eq(mapped.parts.length(), 2)

  // revive_snapshot
  let seed = initial_snapshot()
  let c0 = seed.chats[0]
  let with_stalled : Snapshot = {
    ..seed,
    chats: [
      {
        ..c0,
        messages: [
          {
            id: "a",
            author: "you",
            kind: TextKind,
            text: "go",
            at: 1L,
            state: Complete,
            phase: None,
            reply: None,
          },
          {
            id: "b",
            author: "bot-patch",
            kind: TextKind,
            text: "half an answer",
            at: 2L,
            state: Thinking,
            phase: Some("Running read_text_file"),
            reply: None,
          },
          {
            id: "c",
            author: "bot-patch",
            kind: TextKind,
            text: "",
            at: 3L,
            state: Thinking,
            phase: None,
            reply: None,
          },
          {
            id: "d",
            author: "bot-patch",
            kind: TextKind,
            text: "done",
            at: 4L,
            state: Complete,
            phase: Some("Thinking"),
            reply: None,
          },
        ],
      },
    ],
  }
  let (revived, rev_changed) = revive_snapshot(with_stalled)
  assert_true(rev_changed)
  assert_eq(revived.chats[0].messages[0].state, Complete)
  assert_eq(revived.chats[0].messages[1].state, Failed)
  assert_eq(revived.chats[0].messages[1].text, "half an answer")
  assert_true(revived.chats[0].messages[1].phase is None)
  assert_eq(revived.chats[0].messages[2].text, STOPPED_MSG)
  assert_eq(revived.chats[0].messages[2].state, Failed)
  assert_eq(revived.chats[0].messages[3].state, Complete)
  assert_true(revived.chats[0].messages[3].phase is None)

  let (_, healthy_changed) = revive_snapshot(seed)
  assert_false(healthy_changed)
}

///|
test "lorca-state: snapshot JSON round-trip, fallback on corrupt input, unmounted storage, and hydration" {
  let storage = LorcaStorage::new()
  let seed = initial_snapshot()
  assert_eq(seed.bots.length(), 5)
  assert_eq(seed.chats.length(), 10)
  assert_eq(seed.chats[8].messages.length(), 400) // chat-window-stress

  assert_true(storage.save_snapshot(seed) is Ok(_))
  let loaded = storage.load_snapshot()
  assert_true(loaded is Some(_))
  let back = loaded.unwrap()
  assert_eq(back.bots.length(), seed.bots.length())
  assert_eq(back.devices.length(), seed.devices.length())
  assert_eq(back.chats.length(), seed.chats.length())
  assert_eq(back.plugins.length(), seed.plugins.length())
  assert_eq(back.rules.length(), seed.rules.length())
  assert_eq(back.routines.length(), seed.routines.length())
  assert_eq(back.providers.length(), seed.providers.length())
  assert_eq(back.prefs.selection, seed.prefs.selection)
  assert_eq(back.device_id, "dev-workbench")

  // Malformed / wrong-version documents fall back to None
  assert_true(snapshot_from_json("{not json") is None)
  assert_true(snapshot_from_json("{\"version\":2}") is None)
  assert_true(
    snapshot_from_json("{\"version\":1,\"prefs\":{},\"chats\":[]}") is None,
  )

  // Unmounted storage reports save failure cleanly
  let unmounted = LorcaStorage::new(mounted=false)
  assert_true(unmounted.load_snapshot() is None)
  assert_true(unmounted.save_snapshot(seed) is Err(_))

  // Persisted deviceId hydrates into initial_lorca_model
  let custom : Snapshot = { ..seed, device_id: "persisted-fixture", }
  assert_true(storage.save_snapshot(custom) is Ok(_))
  let hydrated = initial_lorca_model(storage~)
  assert_eq(hydrated.device_id, "persisted-fixture")
}

///|
test "lorca-history: SQLite lorca_thread_messages persistence, system filtering, thread isolation, and error handling" {
  let drv : &@caps_db.SqliteDriver = @caps_db.MemorySqliteDriver::new()
  let conn = drv.open(":memory:", options=@caps_db.OpenOptions::default())
  let store = AgentHistoryStore::from_conn(conn)

  store.append_turn("chat-restart", "first question", "answer 1")
  store.append_turn("chat-restart", "second question", "answer 2")
  let rows = store.load_thread("chat-restart")
  assert_eq(rows.length(), 4)
  assert_eq(rows.map(fn(r) { r.role }), [
    "user", "assistant", "user", "assistant",
  ])
  assert_eq(rows[0].content, "first question")
  assert_eq(rows[3].content, "answer 2")

  // System prompts are never persisted
  store.commit_messages("chat-noprompt", [
    { role: "system", content: "You are a bot.", },
    { role: "user", content: "hello", },
    { role: "assistant", content: "ok", },
  ])
  let clean = store.load_thread("chat-noprompt")
  assert_eq(clean.length(), 2)
  assert_false(clean.any(fn(m) { m.role == "system" }))

  // Two threads stay isolated
  store.append_turn("chat-a", "belongs to A", "ok A")
  store.append_turn("chat-b", "belongs to B", "ok B")
  assert_eq(store.load_thread("chat-a")[0].content, "belongs to A")
  assert_eq(store.load_thread("chat-b")[0].content, "belongs to B")

  // Corrupt table shape raises StorageError
  let bad_conn = drv.open(":memory:", options=@caps_db.OpenOptions::default())
  bad_conn.exec("CREATE TABLE lorca_thread_messages (thread_id TEXT);")
  bad_conn.exec(
    "INSERT INTO lorca_thread_messages (thread_id) VALUES ('chat-broken');",
  )
  let bad_store = AgentHistoryStore::from_conn(bad_conn)
  let err_res : Result[Array[HistoryMessage], HistoryError] = Ok(
    bad_store.load_thread("chat-broken"),
  ) catch {
    e => Err(e)
  }
  assert_true(err_res is Err(StorageError(_)))
  conn.close()
  bad_conn.close()
}

///|
test "lorca-reply, tools/sandbox, handoff, and message menu actions" {
  // Helper validation
  let bot_prof : BotProfile = {
    id: "bot-patch",
    name: "Developer",
    instructions: "Small diffs",
    provider: "deepseek",
    model: None,
  }
  assert_eq(
    validate_reply_model(bot_prof, "  "),
    Err("Developer has no API key. Add one in Settings."),
  )
  assert_eq(
    validate_reply_model({ ..bot_prof, provider: "opencode", }, "sk-test"),
    Err("No endpoint is configured for the opencode provider."),
  )
  assert_eq(validate_reply_model(bot_prof, " sk-live-9 "), Ok("deepseek-chat"))
  assert_eq(
    failure_text("  ", "ModelProtocolError"),
    "The run failed: ModelProtocolError",
  )
  assert_eq(failure_text("no host", "other"), "The run failed: no host")

  // Mount sandbox + history DB
  let storage = LorcaStorage::new()
  storage.sandbox.write_text("note.txt", "hello from the note")
  let drv : &@caps_db.SqliteDriver = @caps_db.MemorySqliteDriver::new()
  let conn = drv.open(":memory:", options=@caps_db.OpenOptions::default())
  let hist = AgentHistoryStore::from_conn(conn)

  // Path escape protection & missing file
  assert_true(
    tool_read_text_file(storage.sandbox, true, "../secret").has_prefix("error:"),
  )
  assert_eq(
    tool_read_text_file(storage.sandbox, true, "missing.txt"),
    "error: no such file: missing.txt",
  )

  let m = initial_lorca_model(storage~, history=Some(hist))
  // 1. Read tool via chat prompt
  ignore(apply_lorca_msg(SelectChat("chat-patch"), m))
  ignore(apply_lorca_msg(SendMessage("read note.txt"), m))
  let c_patch = m.find_chat("chat-patch").unwrap()
  let last_reply = c_patch.messages[c_patch.messages.length() - 1]
  assert_eq(last_reply.state, Complete)
  assert_true(last_reply.text.contains("hello from the note"))

  // 2. Write tool via chat prompt
  ignore(apply_lorca_msg(SendMessage("write out.txt written by the tool"), m))
  assert_eq(storage.sandbox.read_text("out.txt"), "written by the tool")

  // 3. List tool
  ignore(apply_lorca_msg(SendMessage("list"), m))
  let listed = m.find_chat("chat-patch").unwrap().messages
  assert_true(listed[listed.length() - 1].text.contains("note.txt"))

  // 4. Disabling filesystem plugin blocks tool dispatch
  ignore(apply_lorca_msg(TogglePlugin("filesystem"), m))
  assert_true(
    dispatch_sandbox_tool(
      storage.sandbox,
      true,
      false,
      "read_text_file",
      "note.txt",
      "",
      m.rules,
      m.auto_review,
    )
    is Err(_),
  )

  // 5. Missing API key surfaces on message
  ignore(apply_lorca_msg(SetProviderKey("deepseek", ""), m))
  ignore(apply_lorca_msg(SendMessage("hello without key"), m))
  let after_no_key = m.find_chat("chat-patch").unwrap().messages
  let no_key_msg = after_no_key[after_no_key.length() - 1]
  assert_eq(no_key_msg.state, Failed)
  assert_true(no_key_msg.text.contains("has no API key"))

  // 6. Handoff from Project Manager to Writer
  ignore(apply_lorca_msg(SelectChat("chat-nova"), m))
  let quill_before = m.find_chat("chat-quill").unwrap().messages.length()
  ignore(apply_lorca_msg(SendMessage("Ask Writer to draft release notes."), m))
  let nova_msgs = m.find_chat("chat-nova").unwrap().messages
  assert_true(nova_msgs.any(fn(msg) { msg.kind == HandoffKind }))
  let quill_after = m.find_chat("chat-quill").unwrap().messages.length()
  assert_eq(quill_after, quill_before + 1)

  // 7. Message menu: Copy & Delete (including stopping thinking row)
  @caps_bundle.reset_cap_bundle()
  let last_id = nova_msgs[nova_msgs.length() - 1].id
  ignore(apply_lorca_msg(CopyMessage(last_id), m))
  assert_eq(m.notice, "Copied.")

  // Inject thinking row then delete it -> sets stop_request_id
  let thinking_id = "msg-thinking-probe"
  m.chats = m.chats.map(fn(c) {
    if c.id == "chat-nova" {
      let next = c.messages.copy()
      next.push({
        id: thinking_id,
        author: "bot-nova",
        kind: TextKind,
        text: "partial",
        at: 100L,
        state: Thinking,
        phase: Some("Thinking"),
        reply: None,
      })
      { ..c, messages: next, }
    } else {
      c
    }
  })
  ignore(apply_lorca_msg(RemoveMessage(thinking_id), m))
  assert_eq(m.stop_request_id, thinking_id)
  assert_false(
    m.find_chat("chat-nova").unwrap().messages.any(fn(x) { x.id == thinking_id }),
  )
  conn.close()
}

///|
test "lorca UI shell, all 7 settings panes, marketplace, windowing, dialogs, and CoLayer mount" {
  let storage = LorcaStorage::new()
  let drv : &@caps_db.SqliteDriver = @caps_db.MemorySqliteDriver::new()
  let conn = drv.open(":memory:", options=@caps_db.OpenOptions::default())
  let hist = AgentHistoryStore::from_conn(conn)

  let engine = @effect_ui.TestEngine::new()
  let rt = engine.mount(lorca_comp(storage~, history=Some(hist)))

  // Verify initial Launch room + 400-msg windowing on Window stress
  assert_true(engine.snapshot_json().stringify().contains("Launch room"))
  assert_true(engine.click("chat-row-chat-window-stress"))
  assert_true(engine.snapshot_json().stringify().contains("Load older"))
  assert_true(engine.click("btn-load-older"))
  assert_true(rt.current_model().window_start < 360)

  // Toggle inspector, open command palette, open Marketplace, install Sentry
  assert_true(engine.click("btn-chrome-info"))
  assert_false(rt.current_model().prefs.shows_inspector)
  assert_true(engine.click("btn-chrome-palette"))
  assert_true(engine.snapshot_json().stringify().contains("Esc closes"))
  assert_true(engine.click("btn-palette-close"))

  assert_true(engine.click("btn-open-marketplace"))
  assert_true(engine.snapshot_json().stringify().contains("Marketplace"))
  assert_true(engine.click("btn-install-sentry"))
  assert_true(rt.current_model().plugins.any(fn(p) { p.id == "sentry" }))
  assert_true(engine.click("btn-chrome-back"))

  // Open Settings and exercise ALL 7 settings panes
  assert_true(engine.click("btn-open-settings"))
  for pane in settings_panes() {
    let pid = pane_id(pane)
    assert_true(engine.click("settings-tab-\{pid}"))
    assert_true(engine.snapshot_json().stringify().contains(pane_title(pane)))
  }

  // Test interactions inside specific panes
  assert_true(engine.click("settings-tab-general"))
  assert_true(engine.click("sw-timestamps"))
  assert_false(rt.current_model().prefs.show_timestamps)

  assert_true(engine.click("settings-tab-providers"))
  assert_true(engine.submit("input-provider-key-grok", "xai-test-123456"))
  assert_true(
    rt.current_model().providers.any(fn(p) { p.kind == "grok" && p.connected }),
  )

  assert_true(engine.click("settings-tab-auto-review"))
  assert_true(engine.click("btn-cycle-rule-ar-1"))
  assert_eq(rt.current_model().rules[0].behavior, Ask)
  assert_true(engine.click("btn-add-rule-open"))
  assert_true(engine.input("input-rule-text", "allow read_text_file"))
  assert_true(engine.click("btn-confirm-rule"))
  assert_eq(rt.current_model().rules.length(), 3)

  assert_true(engine.click("settings-tab-plugins"))
  assert_true(engine.click("btn-signin-plugin-linear"))
  assert_true(
    rt.current_model().plugins.any(fn(p) {
      p.id == "linear" && p.state == PluginReady
    }),
  )
  assert_true(engine.click("btn-expand-plugin-filesystem"))
  assert_true(engine.snapshot_json().stringify().contains("read_text_file"))

  assert_true(engine.click("settings-tab-bots"))
  assert_true(engine.click("btn-run-routine-rt-checklist"))
  assert_true(
    rt.current_model().routines.any(fn(r) {
      r.id == "rt-checklist" && r.outcome == "sent"
    }),
  )

  assert_true(engine.click("settings-tab-device"))
  assert_true(engine.click("btn-select-device-dev-studio"))
  assert_eq(rt.current_model().device_id, "dev-studio")

  assert_true(engine.click("settings-tab-advanced"))
  assert_true(engine.click("btn-show-onboarding"))
  assert_false(rt.current_model().prefs.had_identity)
  assert_true(engine.click("btn-onboarding-continue"))
  assert_true(rt.current_model().prefs.had_identity)
  assert_true(engine.click("btn-open-settings"))
  assert_true(engine.click("settings-tab-advanced"))
  assert_true(engine.click("btn-restore-demo"))
  assert_eq(rt.current_model().device_id, "dev-workbench")

  rt.unmount()

  // Also verify @components.sidebar_shell mounts dynamic rail items under TestEngine::mount_view
  @theme.reset_app_theme()
  let sb_engine = @effect_ui.TestEngine::new()
  let sb_model = initial_lorca_model(
    storage=LorcaStorage::new(),
    history=Some(hist),
  )
  ignore(apply_lorca_msg(SelectSettings(General), sb_model))
  let mounted_sb = sb_engine.mount_view(fn() {
    view_lorca(sb_model, fn(_) { () }).map(fn(_) { () })
  })
  assert_true(
    sb_engine.find_by_test_id("lorca-settings-shell-item-general") is Some(_),
  )
  assert_true(
    sb_engine.find_by_test_id("lorca-settings-shell-item-advanced") is Some(_),
  )
  mounted_sb.unmount()

  // NativeSession (opraying/ui-host) mount smoke check
  @theme.reset_app_theme()
  let mock = @testing.MockNativeHost::new(viewport_w=1100.0, viewport_h=720.0)
  let session = @testing.NativeSession::mount_view(mock.host_ops(), fn() {
    app()
  })
  ignore(session.step_frame(16.0))
  let snap = mock.snapshot_json().stringify()
  assert_true(snap.contains("Launch room") || snap.contains("Lorca"))
  session.close()
  conn.close()
}
