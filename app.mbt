///|
/// Top-level workspace shell (`@components.title_bar` with glass/trailing/back chrome,
/// `@components.sidebar_shell`, TEA `Program`, and CoLayer `app()` entry).

///|
fn title_and_subtitle(model : LorcaModel) -> (String, String) {
  match model.selection {
    SettingsSel(pane) =>
      ("Settings — \{pane_title(pane)}", "Lorca Preferences")
    MarketplaceSel => ("Marketplace", "Plugins the CLI can install")
    ChatSel(id) =>
      match model.find_chat(id) {
        Some(chat) => {
          let title = chat_title(chat, model.bots)
          let names : Array[String] = []
          for bid in chat.bot_ids {
            match model.find_bot(bid) {
              Some(b) => names.push(b.name)
              None => ()
            }
          }
          let sub = if names.length() == 0 {
            "No bots"
          } else {
            names.join(" · ")
          }
          (title, sub)
        }
        None => ("Lorca", "")
      }
  }
}

///|
let lorca_msg_key : @view.SlotKey[LorcaMsg] = @view.SlotKey::new()

///|
pub fn view_lorca(
  model : LorcaModel,
  dispatch : (LorcaMsg) -> Unit,
) -> @view.ViewNode[LorcaMsg, @view.NoEnv] {
  @components.with_kit_ctx(content_key=lorca_msg_key, fn(ctx) {
    let dark = model.theme.resolved_scheme() == @theme.ResolvedScheme::Dark
    let pal = model.theme.palette()
    let (win_title, win_sub) = title_and_subtitle(model)

    let leading : Array[@view.ViewNode[LorcaMsg, @view.NoEnv]] = []
    match model.selection {
      SettingsSel(_) | MarketplaceSel =>
        leading.push(
          @components.button(
            ctx,
            "Back",
            size="sm",
            variant="ghost",
            on_press_msg=BackToLastChat,
            msg_key=lorca_msg_key,
            testid="btn-chrome-back",
          ),
        )
      ChatSel(_) =>
        leading.push(
          @components.button(
            ctx,
            if model.prefs.sidebar_collapsed {
              "Show Sidebar"
            } else {
              "Sidebar"
            },
            size="sm",
            variant="ghost",
            on_press_msg=ToggleSidebar,
            msg_key=lorca_msg_key,
            testid="btn-chrome-sidebar",
          ),
        )
    }

    let trailing : Array[@view.ViewNode[LorcaMsg, @view.NoEnv]] = [
      @components.button(
        ctx,
        "Palette",
        size="sm",
        variant="ghost",
        on_press_msg=TogglePalette,
        msg_key=lorca_msg_key,
        testid="btn-chrome-palette",
      ),
    ]
    match model.selection {
      ChatSel(_) =>
        trailing.push(
          @components.button(
            ctx,
            if model.prefs.shows_inspector {
              "Hide Info"
            } else {
              "Info"
            },
            size="sm",
            variant=if model.prefs.shows_inspector {
              "primary"
            } else {
              "secondary"
            },
            on_press_msg=ToggleInspector,
            msg_key=lorca_msg_key,
            testid="btn-chrome-info",
          ),
        )
      _ => ()
    }

    let bar = @components.title_bar(
      win_title,
      subtitle=win_sub,
      leading~,
      trailing~,
      height=44.0,
      draggable=true,
      theme=Some(model.theme),
      id="lorca-title-bar",
    )

    let border_bg = "bg-[\{@components.hex6(pal.border)}]"
    let body = match model.selection {
      SettingsSel(pane) => settings_shell_view(model, pane, pal, dispatch)
      MarketplaceSel => {
        let row_items : Array[@view.ViewNode[LorcaMsg, @view.NoEnv]] = []
        if !model.prefs.sidebar_collapsed {
          row_items.push(chat_sidebar_view(model, pal, dark, dispatch))
          row_items.push(
            @view.vstack(width=1.0, class="h-full \{border_bg}", []),
          )
        }
        row_items.push(marketplace_view(model, pal, dispatch))
        @view.hstack(class="flex-1 w-full h-full", row_items)
      }
      ChatSel(_) => {
        let row_items : Array[@view.ViewNode[LorcaMsg, @view.NoEnv]] = []
        if !model.prefs.sidebar_collapsed {
          row_items.push(chat_sidebar_view(model, pal, dark, dispatch))
          row_items.push(
            @view.vstack(width=1.0, class="h-full \{border_bg}", []),
          )
        }
        match model.selected_chat() {
          Some(chat) => {
            row_items.push(chat_view(model, chat, pal, dark, dispatch))
            if model.prefs.shows_inspector {
              row_items.push(
                @view.vstack(width=1.0, class="h-full \{border_bg}", []),
              )
              row_items.push(inspector_view(model, chat, pal, dark, dispatch))
            }
          }
          None => row_items.push(empty_chat_view(pal, dispatch))
        }
        @view.hstack(class="flex-1 w-full h-full", row_items)
      }
    }

    @view.vstack(
      testid="lorca-root",
      class="w-full h-full flex-col bg-[\{@components.hex6(pal.canvas)}]",
      [bar, rule_line(pal), body, overlays_view(model, pal, dispatch)],
    )
  })
}

///|
pub fn lorca_comp(
  storage~ : LorcaStorage = LorcaStorage::new(),
  history~ : AgentHistoryStore? = None,
) -> @effect_ui.UiComp[Unit, LorcaModel, LorcaMsg, @effect_ui.NoEnv] {
  let dispatch_ref : Ref[((LorcaMsg) -> Unit)?] = { val: None, }
  let dispatch : (LorcaMsg) -> Unit = fn(msg) {
    match dispatch_ref.val {
      Some(d) => d(msg)
      None => ()
    }
  }
  @effect_ui.unit_component(
    "Lorca",
    shares=[@components.app_kit_env_share()],
    init=fn(ctx) { ctx.set(initial_lorca_model(storage~, history~)) },
    update=update_lorca,
    view=fn(_ctx, model) { view_lorca(model, dispatch) },
    subscriptions=fn(_model) {
      [
        @effect_ui.sub_sync("lorca-dispatch", fn(d) {
          dispatch_ref.val = Some(d)
          fn() { dispatch_ref.val = None }
        }),
      ]
    },
  )
}

///|
pub fn app() -> @view.ViewNode[Unit, @view.NoEnv] {
  @effect_ui.ViewCtx::make(()).child(lorca_comp(), ())
}
