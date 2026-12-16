///|
/// Workspace UI chrome: avatars, chat sidebar, markdown chat view with message
/// windowing & context menu, inspector panel, command palette, dialogs, and onboarding.

///|
fn bg_hex(col : UInt32) -> String {
  "bg-[\{@components.hex6(col)}]"
}

///|
fn text_hex(col : UInt32) -> String {
  "text-[\{@components.hex6(col)}]"
}

///|
pub fn status_dot(on : Bool) -> @view.ViewNode[LorcaMsg, @view.NoEnv] {
  @view.vstack(
    width=8.0,
    height=8.0,
    class="rounded-full \{bg_hex(if on { 0x30d158U } else { 0x8e8e93U })}",
    [],
  )
}

///|
pub fn rule_line(
  pal : @theme.SemanticPalette,
) -> @view.ViewNode[LorcaMsg, @view.NoEnv] {
  @view.vstack(height=1.0, class="w-full \{bg_hex(pal.border)}", [])
}

///|
pub fn section_label(
  text : String,
  pal : @theme.SemanticPalette,
) -> @view.ViewNode[LorcaMsg, @view.NoEnv] {
  @view.label(text, class="text-xs font-bold \{text_hex(pal.muted)}")
}

///|
pub fn muted_text(
  text : String,
  pal : @theme.SemanticPalette,
  size~ : String = "xs",
) -> @view.ViewNode[LorcaMsg, @view.NoEnv] {
  let sz = if size == "sm" { "text-sm" } else { "text-xs" }
  @view.label(text, class="\{sz} \{text_hex(pal.muted)}")
}

///|
pub fn avatar_view(
  bot : Bot?,
  dark : Bool,
  size~ : Double = 32.0,
  label~ : String = "",
) -> @view.ViewNode[LorcaMsg, @view.NoEnv] {
  let glyph = match bot {
    Some(b) =>
      avatar_glyph(if label != "" && b.name == "" { label } else { b.name })
    None => avatar_glyph(if label != "" { label } else { "?" })
  }
  let accent = match bot {
    Some(b) => b.accent
    None => Indigo
  }
  @view.vstack(
    width=size,
    height=size,
    class="items-center justify-center rounded-full overflow-hidden \{bg_hex(accent_u32(accent, dark))}",
    [@view.label(glyph, class="text-xs font-bold text-white")],
  )
}

///|
pub fn avatar_cluster_view(
  bots : Array[Bot],
  dark : Bool,
  slot~ : Double = 32.0,
  label~ : String = "",
) -> @view.ViewNode[LorcaMsg, @view.NoEnv] {
  if bots.length() == 0 {
    return avatar_view(None, dark, size=slot, label~)
  }
  if bots.length() == 1 {
    let single_label = if label != "" && label != bots[0].name {
      label
    } else {
      bots[0].name
    }
    return avatar_view(Some(bots[0]), dark, size=slot, label=single_label)
  }
  let first = bots[0]
  let second = bots[1]
  let sub = (slot * 0.6).round()
  @view.hstack(
    width=slot,
    height=slot,
    class="items-center justify-center gap-0.5",
    [
      avatar_view(Some(first), dark, size=sub),
      avatar_view(Some(second), dark, size=sub),
    ],
  )
}

///|
fn bots_for_chat(chat : Chat, all_bots : Array[Bot]) -> Array[Bot] {
  let out : Array[Bot] = []
  for id in chat.bot_ids {
    for b in all_bots {
      if b.id == id {
        out.push(b)
        break
      }
    }
  }
  out
}

///|
pub fn chat_sidebar_view(
  model : LorcaModel,
  pal : @theme.SemanticPalette,
  dark : Bool,
  _dispatch : (LorcaMsg) -> Unit,
) -> @view.ViewNode[LorcaMsg, @view.NoEnv] {
  @components.with_kit_ctx(content_key=lorca_msg_key, fn(ctx) {
    let rows = model.ordered_chats()
    let here = model.here_device()
    let online = match here {
      Some(d) => d.status == Online
      None => true
    }
    let here_name = match here {
      Some(d) => d.name
      None => "This Mac"
    }
    let selected_chat_id = match model.selection {
      ChatSel(id) => id
      _ => ""
    }

    let row_nodes : Array[@view.ViewNode[LorcaMsg, @view.NoEnv]] = []
    for chat in rows {
      let cid = chat.id
      let is_sel = selected_chat_id == cid
      let chat_bots = bots_for_chat(chat, model.bots)
      let title = chat_title(chat, model.bots)
      let preview = chat_preview(chat)
      let time_str = if chat.messages.length() > 0 {
        stamp_label(
          chat.messages[chat.messages.length() - 1].at,
          model.clock_ms,
        )
      } else {
        ""
      }
      let sub_color = text_hex(if is_sel { pal.on_accent } else { pal.muted })
      let title_color = text_hex(if is_sel { pal.on_accent } else { pal.label })
      let meta_children : Array[@view.ViewNode[LorcaMsg, @view.NoEnv]] = []
      if chat.pinned {
        meta_children.push(@components.badge(ctx, label="Pin", tone="info"))
      }
      if time_str != "" {
        meta_children.push(@view.label(time_str, class="text-xs \{sub_color}"))
      }
      let bottom_children : Array[@view.ViewNode[LorcaMsg, @view.NoEnv]] = [
        @view.label(preview, class="flex-1 text-xs truncate \{sub_color}"),
      ]
      if chat.unread > 0 {
        bottom_children.push(
          @view.box(
            class="px-1.5 py-0.5 rounded-full items-center justify-center \{bg_hex(pal.accent)}",
            [
              @view.label(
                "\{chat.unread}",
                class="text-xs text-white font-bold",
              ),
            ],
          ),
        )
      }
      row_nodes.push(
        @view.row_button(
          testid="chat-row-\{cid}",
          class="w-full px-2 py-2 rounded-lg flex-row items-center gap-2 \{bg_hex(if is_sel { pal.accent } else { pal.panel })}",
          on_press=SelectChat(cid),
          [
            avatar_cluster_view(chat_bots, dark, slot=32.0, label=title),
            @view.vstack(class="flex-1 gap-0.5 overflow-hidden", [
              @view.hstack(class="w-full items-center justify-between gap-1", [
                @view.label(
                  title,
                  class="flex-1 text-xs font-bold truncate \{title_color}",
                ),
                @view.hstack(class="items-center gap-1", meta_children),
              ]),
              @view.hstack(
                class="w-full items-center justify-between gap-1",
                bottom_children,
              ),
            ]),
          ],
        ),
      )
    }

    if row_nodes.length() == 0 {
      row_nodes.push(
        @view.label(
          "No matching chats.",
          class="text-xs p-3 \{text_hex(pal.muted)}",
          testid="sidebar-empty",
        ),
      )
    }

    @view.vstack(
      testid="lorca-sidebar",
      width=260.0,
      class="h-full flex-col \{bg_hex(pal.panel)}",
      [
        @view.hstack(
          class="w-full px-3 py-2 items-center justify-between gap-2",
          [
            @view.vstack(class="flex-1", [
              @view.label(
                "Lorca",
                class="text-sm font-bold \{text_hex(pal.label)}",
              ),
              @view.label(here_name, class="text-xs \{text_hex(pal.muted)}"),
            ]),
            @view.hstack(class="items-center gap-1", [
              @components.button(
                ctx,
                "New",
                size="sm",
                variant="secondary",
                on_press_msg=NewChat(None),
                msg_key=lorca_msg_key,
                testid="btn-new-chat",
              ),
              @components.button(
                ctx,
                "Room",
                size="sm",
                variant="ghost",
                on_press_msg=NewGroup,
                msg_key=lorca_msg_key,
                testid="btn-new-room",
              ),
            ]),
          ],
        ),
        @view.box(class="w-full px-3 pb-2", [
          @view.text_field(
            value=model.query,
            placeholder="Search",
            class="w-full h-8 px-2 rounded-md text-xs \{bg_hex(pal.surface)} \{text_hex(pal.label)}",
            on_edit=fn(q) { SetQuery(q) },
            testid="sidebar-search",
          ),
        ]),
        @view.scroll(
          testid="sidebar-chat-list",
          class="flex-1 w-full px-2 gap-1",
          row_nodes,
        ),
        rule_line(pal),
        @view.hstack(
          class="w-full px-3 py-2 items-center justify-between gap-2",
          [
            @view.hstack(class="items-center gap-1", [
              @components.button(
                ctx,
                "Settings",
                size="sm",
                variant="ghost",
                on_press_msg=SelectSettings(General),
                msg_key=lorca_msg_key,
                testid="btn-open-settings",
              ),
              @components.button(
                ctx,
                "Marketplace",
                size="sm",
                variant="ghost",
                on_press_msg=SelectMarketplace,
                msg_key=lorca_msg_key,
                testid="btn-open-marketplace",
              ),
            ]),
            @view.hstack(class="items-center gap-1", [
              status_dot(online),
              muted_text(if online { "Online" } else { "Offline" }, pal),
            ]),
          ],
        ),
      ],
    )
  })
}

///|
fn render_message_parts(
  ctx : @view.ViewCtx[@view.Dyn],
  m : Msg,
  pal : @theme.SemanticPalette,
) -> Array[@view.ViewNode[LorcaMsg, @view.NoEnv]] {
  let parts = parts_from_msg(m)
  let out : Array[@view.ViewNode[LorcaMsg, @view.NoEnv]] = []
  for part in parts {
    match part {
      ToolCallPart(name~, running~, ..) =>
        out.push(
          @components.badge(
            ctx,
            label=if running { "Running \{name}" } else { "Ran \{name}" },
            tone=if running { "warning" } else { "success" },
            testid="msg-tool-\{m.id}",
          ),
        )
      ReasoningPart(text~, ..) =>
        out.push(
          @view.label(
            text,
            class="text-xs italic \{text_hex(pal.muted)}",
            testid="msg-reason-\{m.id}",
          ),
        )
      TextPart(text~, streaming~) =>
        if text != "" {
          if m.state == Failed {
            out.push(
              @view.label(
                text,
                class="text-xs \{text_hex(pal.danger)}",
                testid="msg-text-\{m.id}",
              ),
            )
          } else {
            out.push(
              @components.markdown_document(
                text,
                streaming~,
                cjk_spacing=true,
                id="msg-md-\{m.id}",
              ),
            )
          }
        }
    }
  }
  out
}

///|
fn render_message_row(
  model : LorcaModel,
  m : Msg,
  pal : @theme.SemanticPalette,
  dark : Bool,
) -> @view.ViewNode[LorcaMsg, @view.NoEnv] {
  @components.with_kit_ctx(content_key=lorca_msg_key, fn(ctx) {
    let outgoing = m.author == "you"
    let is_notice = m.kind == NoticeKind || m.author == "system"
    let bot = if outgoing || is_notice {
      None
    } else {
      model.find_bot(m.author)
    }
    let author_label = if outgoing {
      "You"
    } else if m.kind == HandoffKind {
      "Handoff"
    } else if is_notice {
      "System"
    } else {
      match bot {
        Some(b) => b.name
        None => "Bot"
      }
    }
    let author_color = match bot {
      Some(b) => accent_u32(b.accent, dark)
      None => if outgoing { pal.on_accent } else { pal.muted }
    }

    let bubble_children : Array[@view.ViewNode[LorcaMsg, @view.NoEnv]] = []
    if !outgoing {
      bubble_children.push(
        @view.hstack(class="w-full items-center justify-between gap-2", [
          @view.label(
            author_label,
            class="text-xs font-bold \{text_hex(author_color)}",
          ),
          if m.kind == HandoffKind {
            @components.badge(ctx, label="Handoff", tone="info")
          } else {
            @view.box([])
          },
        ]),
      )
    }
    match m.reply {
      Some(quote_text) =>
        bubble_children.push(
          @view.box(
            class="px-2 py-1 rounded border-l-2 \{bg_hex(pal.surface)}",
            [@view.label(quote_text, class="text-xs \{text_hex(pal.muted)}")],
          ),
        )
      None => ()
    }
    for node in render_message_parts(ctx, m, pal) {
      bubble_children.push(node)
    }

    let footer_items : Array[@view.ViewNode[LorcaMsg, @view.NoEnv]] = []
    if model.prefs.show_timestamps && m.state != Thinking {
      footer_items.push(
        @view.label(
          stamp_label(m.at, model.clock_ms),
          class="text-xs \{text_hex(pal.muted)}",
        ),
      )
    }
    if m.state == Thinking {
      let mid = m.id
      footer_items.push(
        @components.button(
          ctx,
          "Stop",
          size="sm",
          variant="danger",
          on_press_msg=StopReply(mid),
          msg_key=lorca_msg_key,
          testid="btn-stop-\{mid}",
        ),
      )
    }
    let mid = m.id
    let menu_open = model.active_menu_msg_id == Some(mid)
    footer_items.push(
      @components.button(
        ctx,
        if menu_open {
          "Close Menu"
        } else {
          "⋯"
        },
        size="sm",
        variant="ghost",
        on_press_msg=OpenMsgMenu(if menu_open { None } else { Some(mid) }),
        msg_key=lorca_msg_key,
        testid="btn-msg-menu-\{mid}",
      ),
    )
    bubble_children.push(
      @view.hstack(class="w-full items-center justify-end gap-2", footer_items),
    )

    if menu_open {
      let menu_btns : Array[@view.ViewNode[LorcaMsg, @view.NoEnv]] = [
        @components.button(
          ctx,
          "Copy",
          size="sm",
          variant="secondary",
          disabled=m.text == "",
          on_press_msg=CopyMessage(mid),
          msg_key=lorca_msg_key,
          testid="menu-copy-\{mid}",
        ),
        @components.button(
          ctx,
          "Export…",
          size="sm",
          variant="secondary",
          disabled=m.text == "",
          on_press_msg=ExportMessage(mid),
          msg_key=lorca_msg_key,
          testid="menu-export-\{mid}",
        ),
      ]
      if m.state == Thinking {
        menu_btns.push(
          @components.button(
            ctx,
            "Stop",
            size="sm",
            variant="secondary",
            on_press_msg=StopReply(mid),
            msg_key=lorca_msg_key,
            testid="menu-stop-\{mid}",
          ),
        )
      }
      menu_btns.push(
        @components.button(
          ctx,
          "Delete",
          size="sm",
          variant="danger",
          on_press_msg=RemoveMessage(mid),
          msg_key=lorca_msg_key,
          testid="menu-delete-\{mid}",
        ),
      )
      bubble_children.push(
        @view.hstack(
          testid="msg-menu-bar-\{mid}",
          class="w-full pt-1 gap-1 flex-wrap",
          menu_btns,
        ),
      )
    }

    let bubble_bg = bg_hex(
      if outgoing {
        pal.accent
      } else if is_notice {
        pal.surface
      } else {
        pal.raised
      },
    )
    let bubble = @view.vstack(
      testid="msg-row-\{m.id}",
      class="max-w-xl rounded-xl px-3 py-2 gap-1 \{bubble_bg}",
      bubble_children,
    )

    if outgoing {
      @view.hstack(class="w-full justify-end px-3", [bubble])
    } else {
      @view.hstack(class="w-full items-end gap-2 px-3", [
        avatar_view(bot, dark, size=28.0),
        bubble,
      ])
    }
  })
}

///|
pub fn chat_view(
  model : LorcaModel,
  chat : Chat,
  pal : @theme.SemanticPalette,
  dark : Bool,
  _dispatch : (LorcaMsg) -> Unit,
) -> @view.ViewNode[LorcaMsg, @view.NoEnv] {
  @components.with_kit_ctx(content_key=lorca_msg_key, fn(ctx) {
    let title = chat_title(chat, model.bots)
    let total = chat.messages.length()
    let start = model.window_start.max(0).min(total)
    let end = model.window_end.max(start).min(total)

    let msg_nodes : Array[@view.ViewNode[LorcaMsg, @view.NoEnv]] = []
    if start > 0 {
      msg_nodes.push(
        @view.hstack(class="w-full justify-center py-1", [
          @components.button(
            ctx,
            "Load older (\{start} hidden)",
            size="sm",
            variant="secondary",
            on_press_msg=LoadOlderWindow,
            msg_key=lorca_msg_key,
            testid="btn-load-older",
          ),
        ]),
      )
    }
    if total == 0 {
      msg_nodes.push(
        @view.vstack(
          testid="chat-empty-state",
          class="w-full items-center justify-center py-12 gap-1",
          [
            @view.label(title, class="text-sm font-bold \{text_hex(pal.label)}"),
            muted_text("Send a message to start.", pal, size="sm"),
          ],
        ),
      )
    } else {
      for i in start..<end {
        msg_nodes.push(render_message_row(model, chat.messages[i], pal, dark))
      }
    }
    if end < total {
      msg_nodes.push(
        @view.hstack(class="w-full justify-center py-1", [
          @components.button(
            ctx,
            "Load newer (\{total - end} more)",
            size="sm",
            variant="secondary",
            on_press_msg=LoadNewerWindow,
            msg_key=lorca_msg_key,
            testid="btn-load-newer",
          ),
        ]),
      )
    }

    let send_hint = if model.prefs.send_on_return {
      "Message \{title} (Return to send)"
    } else {
      "Message \{title}"
    }

    @view.vstack(testid="lorca-chat-view", class="flex-1 h-full flex-col", [
      @view.scroll(
        testid="chat-message-scroll",
        class="flex-1 w-full py-3 gap-2",
        msg_nodes,
      ),
      rule_line(pal),
      @view.hstack(
        class="w-full px-3 py-2 items-center gap-2 \{bg_hex(pal.panel)}",
        [
          @view.text_field(
            value=model.draft,
            placeholder=send_hint,
            class="flex-1 h-9 px-3 rounded-lg text-sm \{bg_hex(pal.surface)} \{text_hex(pal.label)}",
            on_edit=fn(v) { SetDraft(v) },
            on_submit=fn(v) { SendMessage(v) },
            testid="chat-composer-input",
          ),
          @components.button(
            ctx,
            "Send",
            size="sm",
            variant="primary",
            on_press_msg=SendMessage(model.draft),
            msg_key=lorca_msg_key,
            testid="btn-send-msg",
          ),
        ],
      ),
    ])
  })
}

///|
pub fn empty_chat_view(
  pal : @theme.SemanticPalette,
  _dispatch : (LorcaMsg) -> Unit,
) -> @view.ViewNode[LorcaMsg, @view.NoEnv] {
  @components.with_kit_ctx(content_key=lorca_msg_key, fn(ctx) {
    @view.vstack(
      testid="empty-chat-view",
      class="flex-1 h-full items-center justify-center gap-2",
      [
        @view.label("Lorca", class="text-lg font-bold \{text_hex(pal.label)}"),
        muted_text("Pick a chat, or make a new one.", pal, size="sm"),
        @components.button(
          ctx,
          "New chat",
          size="sm",
          variant="primary",
          on_press_msg=NewChat(None),
          msg_key=lorca_msg_key,
          testid="btn-empty-new-chat",
        ),
      ],
    )
  })
}

///|
pub fn inspector_view(
  model : LorcaModel,
  chat : Chat,
  pal : @theme.SemanticPalette,
  dark : Bool,
  _dispatch : (LorcaMsg) -> Unit,
) -> @view.ViewNode[LorcaMsg, @view.NoEnv] {
  @components.with_kit_ctx(content_key=lorca_msg_key, fn(ctx) {
    let roster = bots_for_chat(chat, model.bots)
    let can_reorder = chat.kind == Group && roster.length() >= 2
    let title = chat_title(chat, model.bots)
    let cid = chat.id

    let avatar_strip : Array[@view.ViewNode[LorcaMsg, @view.NoEnv]] = []
    for i in 0..<roster.length() {
      let bot = roster[i]
      let bid = bot.id
      let strip_item : Array[@view.ViewNode[LorcaMsg, @view.NoEnv]] = [
        avatar_view(Some(bot), dark, size=36.0),
      ]
      if can_reorder && i > 0 {
        let prev_id = roster[i - 1].id
        strip_item.push(
          @components.button(
            ctx,
            "←",
            size="sm",
            variant="ghost",
            on_press_msg=ReorderChatBots(cid, bid, prev_id),
            msg_key=lorca_msg_key,
            testid="btn-reorder-bot-left-\{bid}",
          ),
        )
      }
      avatar_strip.push(@view.vstack(class="items-center gap-1", strip_item))
    }

    let bot_cards : Array[@view.ViewNode[LorcaMsg, @view.NoEnv]] = []
    for bot in roster {
      let mut runner_name = "Runner"
      for d in model.devices {
        if d.id == bot.runner {
          runner_name = d.name
          break
        }
      }
      bot_cards.push(
        @view.hstack(
          class="w-full rounded-lg p-2 gap-2 items-start \{bg_hex(pal.surface)}",
          [
            avatar_view(Some(bot), dark, size=28.0),
            @view.vstack(class="flex-1 gap-0.5", [
              @view.label(
                bot.name,
                class="text-xs font-semibold \{text_hex(pal.label)}",
              ),
              muted_text("\{bot.provider} · \{runner_name}", pal),
              if bot.description != "" {
                muted_text(bot.description, pal)
              } else {
                @view.box([])
              },
            ]),
          ],
        ),
      )
    }

    let input_cls = "w-full h-8 px-2 rounded-md text-xs \{bg_hex(pal.surface)} \{text_hex(pal.label)}"
    let body_nodes : Array[@view.ViewNode[LorcaMsg, @view.NoEnv]] = [
      @view.vstack(class="w-full items-center gap-2 py-2", [
        @view.hstack(class="items-center justify-center gap-2", avatar_strip),
        @view.label(
          title,
          class="w-full text-sm font-bold text-center \{text_hex(pal.label)}",
        ),
        if chat.kind == Group && chat.description != "" {
          @view.label(
            chat.description,
            class="w-full text-xs text-center \{text_hex(pal.muted)}",
          )
        } else {
          @view.box([])
        },
        if can_reorder {
          @view.label(
            "Reorder group bots with ←",
            class="w-full text-xs text-center \{text_hex(pal.muted)}",
          )
        } else {
          @view.box([])
        },
      ]),
      rule_line(pal),
      section_label("Title", pal),
      @view.text_field(
        value=chat.title,
        placeholder=roster.map(fn(b) { b.name }).join(", "),
        class=input_cls,
        on_edit=fn(v) { RenameChat(cid, v) },
        testid="inspector-title-input",
      ),
    ]
    if chat.kind == Group {
      body_nodes.push(section_label("Description", pal))
      body_nodes.push(
        @view.text_field(
          value=chat.description,
          placeholder="What this room is for",
          class=input_cls,
          on_edit=fn(v) { SetChatDescription(cid, v) },
          testid="inspector-desc-input",
        ),
      )
    }
    body_nodes.push(section_label("Bots", pal))
    body_nodes.push(@view.vstack(class="w-full gap-1.5", bot_cards))

    @view.vstack(
      testid="inspector-panel",
      width=260.0,
      class="h-full flex-col \{bg_hex(pal.panel)}",
      [
        @view.scroll(class="flex-1 w-full px-3 py-2 gap-2", body_nodes),
        rule_line(pal),
        @view.hstack(class="w-full px-3 py-2 gap-2", [
          @components.button(
            ctx,
            if chat.pinned {
              "Unpin"
            } else {
              "Pin"
            },
            size="sm",
            variant="secondary",
            on_press_msg=TogglePin(cid),
            msg_key=lorca_msg_key,
            testid="btn-inspector-pin",
          ),
          @components.button(
            ctx,
            "Delete",
            size="sm",
            variant="danger",
            on_press_msg=OpenDialog(Some(DeleteDialog)),
            msg_key=lorca_msg_key,
            testid="btn-inspector-delete",
          ),
        ]),
      ],
    )
  })
}

///|
pub fn overlays_view(
  model : LorcaModel,
  pal : @theme.SemanticPalette,
  dispatch : (LorcaMsg) -> Unit,
) -> @view.ViewNode[LorcaMsg, @view.NoEnv] {
  @components.with_kit_ctx(content_key=lorca_msg_key, fn(ctx) {
    let children : Array[@view.ViewNode[LorcaMsg, @view.NoEnv]] = []
    let input_cls = "w-full h-8 px-2 rounded-md text-xs \{bg_hex(pal.surface)} \{text_hex(pal.label)}"

    // Command Palette
    if model.palette_open {
      let needle = model.palette_query.trim().to_owned().to_lower()
      let palette_rows : Array[@view.ViewNode[LorcaMsg, @view.NoEnv]] = []
      fn push_pal_row(
        id : String,
        title : String,
        detail : String,
        on_run : () -> Unit,
      ) {
        if needle == "" ||
          title.to_lower().contains(needle) ||
          detail.to_lower().contains(needle) {
          palette_rows.push(
            @components.button(
              ctx,
              "\{title} — \{detail}",
              size="sm",
              variant="ghost",
              on_press=fn(_) {
                on_run()
                dispatch(SetPaletteOpen(false))
              },
              class="w-full justify-between \{bg_hex(pal.surface)}",
              testid="palette-item-\{id}",
            ),
          )
        }
      }
      push_pal_row("new", "New chat", "Chat", fn() { dispatch(NewChat(None)) })
      push_pal_row("room", "New room", "Chat", fn() { dispatch(NewGroup) })
      push_pal_row("settings", "Settings", "Window", fn() {
        dispatch(SelectSettings(General))
      })
      push_pal_row("side", "Toggle sidebar", "Window", fn() {
        dispatch(ToggleSidebar)
      })
      push_pal_row("info", "Toggle info", "Window", fn() {
        dispatch(ToggleInspector)
      })
      for c in model.chats {
        let cid = c.id
        push_pal_row(cid, chat_title(c, model.bots), "Open chat", fn() {
          dispatch(SelectChat(cid))
        })
      }
      for p in settings_panes() {
        let pane = p
        push_pal_row(pane_id(pane), pane_title(pane), "Settings", fn() {
          dispatch(SelectSettings(pane))
        })
      }
      children.push(
        @view.vstack(
          testid="lorca-palette",
          class="w-full p-4 items-center justify-center",
          [
            @view.vstack(
              class="w-96 rounded-xl p-3 gap-2 shadow-lg \{bg_hex(pal.panel)}",
              [
                @view.text_field(
                  value=model.palette_query,
                  placeholder="Search chats, settings, commands",
                  class=input_cls,
                  on_edit=fn(q) { SetPaletteQuery(q) },
                  testid="palette-search",
                ),
                @view.scroll(class="w-full max-h-60 gap-1", palette_rows),
                @view.hstack(class="w-full items-center justify-between", [
                  muted_text("Esc closes", pal),
                  @components.button(
                    ctx,
                    "Close",
                    size="sm",
                    variant="ghost",
                    on_press_msg=SetPaletteOpen(false),
                    msg_key=lorca_msg_key,
                    testid="btn-palette-close",
                  ),
                ]),
              ],
            ),
          ],
        ),
      )
    }

    // Modal Dialogs
    match model.dialog {
      Some(DeleteDialog) =>
        children.push(
          @components.card(
            ctx,
            title="Delete this chat?",
            subtitle="Messages in this window are removed. The demo can be restored from Advanced.",
            id="dialog-delete",
            content_key=lorca_msg_key,
            children=[
              @view.hstack(class="gap-2", [
                @components.button(
                  ctx,
                  "Delete",
                  size="sm",
                  variant="danger",
                  on_press_msg=match model.selection {
                    ChatSel(id) => RemoveChat(id)
                    _ => OpenDialog(None)
                  },
                  msg_key=lorca_msg_key,
                  testid="btn-confirm-delete",
                ),
                @components.button(
                  ctx,
                  "Cancel",
                  size="sm",
                  variant="secondary",
                  on_press_msg=OpenDialog(None),
                  msg_key=lorca_msg_key,
                  testid="btn-cancel-dialog",
                ),
              ]),
            ],
          ),
        )
      Some(RenameDialog) =>
        children.push(
          @components.card(
            ctx,
            title="Rename chat",
            id="dialog-rename",
            content_key=lorca_msg_key,
            children=[
              @view.text_field(
                value=model.rename_draft_title,
                placeholder="Title",
                class=input_cls,
                on_edit=fn(v) { SetRenameDraftTitle(v) },
                testid="input-rename-title",
              ),
              @view.hstack(class="gap-2", [
                @components.button(
                  ctx,
                  "Save",
                  size="sm",
                  variant="primary",
                  on_press_msg=CommitRenameChat,
                  msg_key=lorca_msg_key,
                  testid="btn-confirm-rename",
                ),
                @components.button(
                  ctx,
                  "Cancel",
                  size="sm",
                  variant="secondary",
                  on_press_msg=OpenDialog(None),
                  msg_key=lorca_msg_key,
                ),
              ]),
            ],
          ),
        )
      Some(BotDialog) =>
        children.push(
          @components.card(
            ctx,
            title="New bot",
            id="dialog-bot",
            content_key=lorca_msg_key,
            children=[
              @view.text_field(
                value=model.bot_draft_name,
                placeholder="Name",
                class=input_cls,
                on_edit=fn(v) { SetBotDraftName(v) },
                testid="input-bot-name",
              ),
              @view.text_field(
                value=model.bot_draft_desc,
                placeholder="What this bot does",
                class=input_cls,
                on_edit=fn(v) { SetBotDraftDesc(v) },
                testid="input-bot-desc",
              ),
              @view.hstack(class="gap-2", [
                @components.button(
                  ctx,
                  "Create",
                  size="sm",
                  variant="primary",
                  on_press_msg=AddBot,
                  msg_key=lorca_msg_key,
                  testid="btn-confirm-bot",
                ),
                @components.button(
                  ctx,
                  "Cancel",
                  size="sm",
                  variant="secondary",
                  on_press_msg=OpenDialog(None),
                  msg_key=lorca_msg_key,
                ),
              ]),
            ],
          ),
        )
      Some(RuleDialog) =>
        children.push(
          @components.card(
            ctx,
            title="Auto review rule",
            id="dialog-rule",
            content_key=lorca_msg_key,
            children=[
              @view.text_field(
                value=model.rule_draft,
                placeholder="When a tool…",
                class=input_cls,
                on_edit=fn(v) { SetRuleDraft(v) },
                testid="input-rule-text",
              ),
              @view.hstack(class="gap-2", [
                @components.button(
                  ctx,
                  "Add",
                  size="sm",
                  variant="primary",
                  on_press_msg=AddRule,
                  msg_key=lorca_msg_key,
                  testid="btn-confirm-rule",
                ),
                @components.button(
                  ctx,
                  "Cancel",
                  size="sm",
                  variant="secondary",
                  on_press_msg=OpenDialog(None),
                  msg_key=lorca_msg_key,
                ),
              ]),
            ],
          ),
        )
      None => ()
    }

    // First-run Onboarding
    if !model.prefs.had_identity {
      let default_name = match model.here_device() {
        Some(d) => d.name
        None => "This Mac"
      }
      if model.onboarding_name_draft.val == "" {
        model.onboarding_name_draft.val = default_name
      }
      let name_ref = model.onboarding_name_draft
      children.push(
        @view.vstack(
          testid="onboarding-overlay",
          class="w-full p-4 items-center justify-center",
          [
            @components.card(
              ctx,
              title="Welcome to Lorca",
              subtitle="Bots run on your computers. This Mac is the window: chats, settings, and the marketplace.",
              content_key=lorca_msg_key,
              children=[
                @view.text_field(
                  value=name_ref.val,
                  placeholder="Name this Mac",
                  class=input_cls,
                  on_edit=fn(v) {
                    name_ref.val = v
                    Noop
                  },
                  testid="onboarding-name",
                ),
                muted_text(
                  "Name this computer, then continue into the launch room.", pal,
                ),
                @components.button(
                  ctx,
                  "Continue",
                  size="sm",
                  variant="primary",
                  on_press=fn(_) { dispatch(FinishOnboarding(name_ref.val)) },
                  testid="btn-onboarding-continue",
                ),
              ],
            ),
          ],
        ),
      )
    }

    // Toast notice
    if model.notice != "" {
      children.push(
        @view.hstack(
          testid="lorca-notice",
          class="px-3 py-1.5 rounded-lg items-center justify-between gap-2 \{bg_hex(pal.raised)}",
          [
            @view.label(model.notice, class="text-xs \{text_hex(pal.label)}"),
            @components.button(
              ctx,
              "Dismiss",
              size="sm",
              variant="ghost",
              on_press_msg=ClearNotice,
              msg_key=lorca_msg_key,
              testid="btn-dismiss-notice",
            ),
          ],
        ),
      )
    }

    if children.length() == 0 {
      @view.box([])
    } else {
      @view.vstack(class="w-full gap-2 px-3 py-2", children)
    }
  })
}
