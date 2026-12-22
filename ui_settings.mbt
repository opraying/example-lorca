///|
/// Marketplace view and ALL 7 Settings panes (`general`, `providers`,
/// `auto-review`, `plugins`, `bots`, `device`, `advanced`) wrapped in `@components.sidebar_shell`.

///|
fn setting_row(
  title : String,
  detail : String,
  control : @view.ViewNode[LorcaMsg, @view.NoEnv],
  pal : @theme.SemanticPalette,
) -> @view.ViewNode[LorcaMsg, @view.NoEnv] {
  @view.hstack(
    class="w-full rounded-lg px-3 py-2 items-center justify-between gap-3 \{bg_hex(pal.panel)}",
    [
      @view.vstack(class="flex-1 gap-0.5", [
        @view.label(title, class="text-xs font-semibold \{text_hex(pal.label)}"),
        muted_text(detail, pal),
      ]),
      control,
    ],
  )
}

///|
fn toggle_btn(
  on : Bool,
  msg : LorcaMsg,
  id : String,
  dispatch : (LorcaMsg) -> Unit,
) -> @view.ViewNode[LorcaMsg, @view.NoEnv] {
  @components.button(
    if on {
      "ON"
    } else {
      "OFF"
    },
    size="sm",
    variant=if on { "primary" } else { "secondary" },
    on_press=fn(_) { dispatch(msg) },
    testid=id,
  )
}

///|
fn general_pane(
  model : LorcaModel,
  pal : @theme.SemanticPalette,
  dispatch : (LorcaMsg) -> Unit,
) -> @view.ViewNode[LorcaMsg, @view.NoEnv] {
  let desired_app = model.prefs.appearance.to_str()
  if model.appearance_sig.peek() != desired_app {
    ignore(model.appearance_sig.set(desired_app))
  }
  @view.vstack(testid="settings-pane-general", class="w-full gap-2", [
    section_label("Appearance", pal),
    @components.segmented_control(
      segments=[
        @components.Item::new("system", label="System"),
        @components.Item::new("light", label="Light"),
        @components.Item::new("dark", label="Dark"),
      ],
      selected=@view.Bind::signal(model.appearance_sig),
      on_change=fn(k) {
        let pref = appearance_from_str(k).unwrap_or(SystemPref)
        dispatch(SetAppearance(pref))
      },
      testid="seg-appearance",
    ),
    setting_row(
      "System accent",
      "Host accent when published",
      @components.badge(label="Default", tone="info"),
      pal,
    ),
    setting_row(
      "Export chat",
      "Save the open transcript via the system save panel.",
      @components.button(
        "Export…",
        size="sm",
        variant="secondary",
        on_press=fn(_) { dispatch(ExportCurrentChat) },
        testid="btn-export-chat",
      ),
      pal,
    ),
    setting_row(
      "Send on return",
      "Return sends the draft. ⌘↩ always sends.",
      toggle_btn(
        model.prefs.send_on_return,
        SetSendOnReturn(!model.prefs.send_on_return),
        "sw-send-return",
        dispatch,
      ),
      pal,
    ),
    setting_row(
      "Timestamps",
      "Show the time under each message.",
      toggle_btn(
        model.prefs.show_timestamps,
        SetShowTimestamps(!model.prefs.show_timestamps),
        "sw-timestamps",
        dispatch,
      ),
      pal,
    ),
    setting_row(
      "Inspector",
      "Keep chat info beside the thread.",
      toggle_btn(
        model.prefs.shows_inspector,
        SetShowsInspector(!model.prefs.shows_inspector),
        "sw-inspector",
        dispatch,
      ),
      pal,
    ),
  ])
}

///|
fn providers_pane(
  model : LorcaModel,
  pal : @theme.SemanticPalette,
  dispatch : (LorcaMsg) -> Unit,
) -> @view.ViewNode[LorcaMsg, @view.NoEnv] {
  let rows : Array[@view.ViewNode[LorcaMsg, @view.NoEnv]] = [
    muted_text(
      "Keys stay on this Mac. A connected provider can run a bot.",
      pal,
      size="sm",
    ),
  ]
  for p in model.providers {
    let kind = p.kind
    rows.push(
      @view.vstack(
        testid="provider-card-\{kind}",
        class="w-full rounded-lg p-3 gap-2 \{bg_hex(pal.panel)}",
        [
          @view.hstack(class="w-full items-center justify-between", [
            @view.vstack(class="flex-1 gap-0.5", [
              @view.label(
                p.name,
                class="text-xs font-semibold \{text_hex(pal.label)}",
              ),
              muted_text(
                if p.connected {
                  p.detail
                } else {
                  "Not connected"
                },
                pal,
              ),
            ]),
            @components.button(
              if p.connected {
                "Disconnect"
              } else {
                "Connect"
              },
              size="sm",
              variant=if p.connected { "secondary" } else { "primary" },
              on_press=fn(_) { dispatch(ToggleProvider(kind)) },
              testid="btn-provider-toggle-\{kind}",
            ),
          ]),
          @view.text_field(
            value=model.provider_key_drafts.get(kind).unwrap_or(""),
            placeholder="API key",
            class="w-full h-8 px-2 rounded-md text-xs \{bg_hex(pal.surface)} \{text_hex(pal.label)}",
            on_edit=fn(v) { SetProviderKeyDraft(kind, v) },
            on_submit=fn(v) { SetProviderKey(kind, v) },
            testid="input-provider-key-\{kind}",
          ),
        ],
      ),
    )
  }
  @view.vstack(testid="settings-pane-providers", class="w-full gap-2", rows)
}

///|
fn auto_review_pane(
  model : LorcaModel,
  pal : @theme.SemanticPalette,
  dispatch : (LorcaMsg) -> Unit,
) -> @view.ViewNode[LorcaMsg, @view.NoEnv] {
  let rows : Array[@view.ViewNode[LorcaMsg, @view.NoEnv]] = [
    setting_row(
      "Auto review",
      "Tools that match a rule skip the prompt.",
      toggle_btn(
        model.auto_review,
        SetAutoReview(!model.auto_review),
        "sw-auto-review",
        dispatch,
      ),
      pal,
    ),
  ]
  for r in model.rules {
    let rid = r.id
    rows.push(
      @view.hstack(
        testid="rule-row-\{rid}",
        class="w-full rounded-lg px-3 py-2 items-center justify-between gap-2 \{bg_hex(pal.panel)}",
        [
          @view.vstack(class="flex-1 gap-0.5", [
            @view.label(
              r.text,
              class="text-xs font-semibold \{text_hex(pal.label)}",
            ),
            muted_text(if r.tool == "" { "Any tool" } else { r.tool }, pal),
          ]),
          @components.button(
            r.behavior.to_str(),
            size="sm",
            variant="secondary",
            on_press=fn(_) { dispatch(CycleRule(rid)) },
            testid="btn-cycle-rule-\{rid}",
          ),
          @components.button(
            "Remove",
            size="sm",
            variant="danger",
            on_press=fn(_) { dispatch(RemoveRule(rid)) },
            testid="btn-remove-rule-\{rid}",
          ),
        ],
      ),
    )
  }
  rows.push(
    @components.button(
      "Add rule",
      size="sm",
      variant="primary",
      on_press=fn(_) { dispatch(OpenDialog(Some(RuleDialog))) },
      testid="btn-add-rule-open",
    ),
  )
  @view.vstack(testid="settings-pane-auto-review", class="w-full gap-2", rows)
}

///|
fn plugins_pane(
  model : LorcaModel,
  pal : @theme.SemanticPalette,
  dispatch : (LorcaMsg) -> Unit,
) -> @view.ViewNode[LorcaMsg, @view.NoEnv] {
  let rows : Array[@view.ViewNode[LorcaMsg, @view.NoEnv]] = []
  for pl in model.plugins {
    let pid = pl.id
    let expanded = model.expanded_plugin == Some(pid)
    let card_children : Array[@view.ViewNode[LorcaMsg, @view.NoEnv]] = [
      @view.hstack(class="w-full items-center justify-between gap-2", [
        @view.box(
          testid="btn-expand-plugin-\{pid}",
          class="flex-1 flex-col gap-0.5",
          on_press=ToggleExpandPlugin(pid),
          [
            @view.label(
              pl.name,
              class="text-xs font-semibold \{text_hex(pal.label)}",
            ),
            muted_text("\{pl.detail} · \{pl.description}", pal),
          ],
        ),
        toggle_btn(
          pl.enabled,
          TogglePlugin(pid),
          "btn-toggle-plugin-\{pid}",
          dispatch,
        ),
      ]),
    ]
    if pl.state == PluginNeedsAuth {
      card_children.push(
        @components.button(
          "Sign in",
          size="sm",
          variant="primary",
          on_press=fn(_) { dispatch(SignInPlugin(pid)) },
          testid="btn-signin-plugin-\{pid}",
        ),
      )
    }
    if expanded && pl.tools.length() > 0 {
      for t in pl.tools {
        let mode_lbl = if t.read_only { "read" } else { "write" }
        card_children.push(
          muted_text("\{mode_lbl} · \{t.name} — \{t.description}", pal),
        )
      }
    }
    rows.push(
      @view.vstack(
        testid="plugin-card-\{pid}",
        class="w-full rounded-lg p-3 gap-1.5 \{bg_hex(pal.panel)}",
        card_children,
      ),
    )
  }
  @view.vstack(testid="settings-pane-plugins", class="w-full gap-2", rows)
}

///|
fn bots_pane(
  model : LorcaModel,
  pal : @theme.SemanticPalette,
  dispatch : (LorcaMsg) -> Unit,
) -> @view.ViewNode[LorcaMsg, @view.NoEnv] {
  let rows : Array[@view.ViewNode[LorcaMsg, @view.NoEnv]] = [
    @components.button(
      "New bot",
      size="sm",
      variant="primary",
      on_press=fn(_) { dispatch(OpenDialog(Some(BotDialog))) },
      testid="btn-new-bot-open",
    ),
  ]
  for b in model.bots {
    let bid = b.id
    let card_children : Array[@view.ViewNode[LorcaMsg, @view.NoEnv]] = [
      @view.hstack(class="w-full items-center justify-between gap-2", [
        @view.vstack(class="flex-1 gap-0.5", [
          @view.label(
            b.name,
            class="text-xs font-semibold \{text_hex(pal.label)}",
          ),
          muted_text("\{b.provider} · \{b.description}", pal),
        ]),
        @components.button(
          "Message",
          size="sm",
          variant="secondary",
          on_press=fn(_) { dispatch(NewChat(Some(bid))) },
          testid="btn-msg-bot-\{bid}",
        ),
      ]),
    ]
    for rt in model.routines {
      if rt.bot_id == bid {
        let rid = rt.id
        card_children.push(
          @view.hstack(class="w-full items-center justify-between gap-2 pt-1", [
            @view.vstack(class="flex-1", [
              @view.label(rt.name, class="text-xs \{text_hex(pal.label)}"),
              muted_text("\{rt.schedule} · \{rt.outcome}", pal),
            ]),
            toggle_btn(
              rt.enabled,
              ToggleRoutine(rid),
              "btn-toggle-routine-\{rid}",
              dispatch,
            ),
            @components.button(
              "Run",
              size="sm",
              variant="secondary",
              on_press=fn(_) { dispatch(RunRoutine(rid)) },
              testid="btn-run-routine-\{rid}",
            ),
          ]),
        )
      }
    }
    rows.push(
      @view.vstack(
        testid="bot-card-\{bid}",
        class="w-full rounded-lg p-3 gap-1.5 \{bg_hex(pal.panel)}",
        card_children,
      ),
    )
  }
  @view.vstack(testid="settings-pane-bots", class="w-full gap-2", rows)
}

///|
fn device_pane(
  model : LorcaModel,
  pal : @theme.SemanticPalette,
  _dispatch : (LorcaMsg) -> Unit,
) -> @view.ViewNode[LorcaMsg, @view.NoEnv] {
  let rows : Array[@view.ViewNode[LorcaMsg, @view.NoEnv]] = [
    muted_text(
      "Bots run on a computer. This window is the Mac client.",
      pal,
      size="sm",
    ),
  ]
  for d in model.devices {
    let did = d.id
    let on = model.device_id == did
    let title_col = if on { pal.on_accent } else { pal.label }
    let sub_col = if on { pal.on_accent } else { pal.muted }
    let row_bg = bg_hex(if on { pal.accent } else { pal.panel })
    rows.push(
      @view.row_button(
        testid="btn-select-device-\{did}",
        class="w-full rounded-lg px-3 py-2 flex-row items-center gap-2 \{row_bg}",
        on_press=SetDeviceId(did),
        [
          status_dot(d.status == Online),
          @view.vstack(class="flex-1 gap-0.5", [
            @view.label(
              d.name,
              class="text-xs font-semibold \{text_hex(title_col)}",
            ),
            @view.label(
              "\{d.model} · \{d.os}",
              class="text-xs \{text_hex(sub_col)}",
            ),
          ]),
          if d.here {
            @view.label("This Mac", class="text-xs \{text_hex(sub_col)}")
          } else {
            @view.box([])
          },
        ],
      ),
    )
  }
  @view.vstack(testid="settings-pane-device", class="w-full gap-2", rows)
}

///|
fn advanced_pane(
  model : LorcaModel,
  pal : @theme.SemanticPalette,
  dispatch : (LorcaMsg) -> Unit,
) -> @view.ViewNode[LorcaMsg, @view.NoEnv] {
  let input_cls = "h-8 px-2 rounded-md text-xs \{bg_hex(pal.surface)} \{text_hex(pal.label)}"
  @view.vstack(testid="settings-pane-advanced", class="w-full gap-2", [
    section_label("CLI port", pal),
    @view.text_field(
      value="\{model.prefs.cli_port}",
      class="w-48 \{input_cls}",
      on_edit=fn(v) { SetCliPort(v) },
      testid="input-cli-port",
    ),
    section_label("Relay URL", pal),
    @view.text_field(
      value=model.prefs.relay_url,
      placeholder="https://relay.lorca.app",
      class="w-full \{input_cls}",
      on_edit=fn(v) { SetRelayUrl(v) },
      testid="input-relay-url",
    ),
    section_label("Language", pal),
    @components.select(
      items=[@components.Item::new("en", label="English")],
      value=@view.Bind::signal(model.language_sig),
      testid="select-language",
    ),
    muted_text("The desktop app's language list is English in this port.", pal),
    @view.hstack(class="gap-2 pt-1", [
      @components.button(
        "Show onboarding",
        size="sm",
        variant="secondary",
        on_press=fn(_) { dispatch(ResetOnboarding) },
        testid="btn-show-onboarding",
      ),
      @components.button(
        "Restore demo",
        size="sm",
        variant="danger",
        on_press=fn(_) { dispatch(ResetDemo) },
        testid="btn-restore-demo",
      ),
    ]),
  ])
}

///|
pub fn settings_pane_content(
  model : LorcaModel,
  pane : SettingsPane,
  pal : @theme.SemanticPalette,
  dispatch : (LorcaMsg) -> Unit,
) -> @view.ViewNode[LorcaMsg, @view.NoEnv] {
  match pane {
    General => general_pane(model, pal, dispatch)
    Providers => providers_pane(model, pal, dispatch)
    AutoReview => auto_review_pane(model, pal, dispatch)
    Plugins => plugins_pane(model, pal, dispatch)
    Bots => bots_pane(model, pal, dispatch)
    DevicePane => device_pane(model, pal, dispatch)
    Advanced => advanced_pane(model, pal, dispatch)
  }
}

///|
pub fn settings_shell_view(
  model : LorcaModel,
  pane : SettingsPane,
  pal : @theme.SemanticPalette,
  dispatch : (LorcaMsg) -> Unit,
) -> @view.ViewNode[LorcaMsg, @view.NoEnv] {
  ignore(model.settings_sidebar.select(pane_id(pane)))
  let tab_chips : Array[@view.ViewNode[LorcaMsg, @view.NoEnv]] = []
  for p in settings_panes() {
    let pid = pane_id(p)
    tab_chips.push(
      @components.chip(
        pane_title(p),
        initial=p == pane,
        on_press=fn() { dispatch(SelectSettings(p)) },
        testid="settings-tab-\{pid}",
      ),
    )
  }
  @components.sidebar_shell(
    model.settings_sidebar,
    fn() {
      @view.scroll(
        testid="settings-pane-scroll",
        class="flex-1 h-full p-4 gap-3",
        [
          @view.hstack(class="w-full gap-1 flex-wrap", tab_chips),
          @view.label(
            pane_title(pane),
            class="text-base font-bold \{text_hex(pal.label)}",
            testid="settings-pane-title",
          ),
          rule_line(pal),
          settings_pane_content(model, pane, pal, dispatch),
        ],
      )
    },
    on_select=fn(selected_id) {
      match pane_from_id(selected_id) {
        Some(next_pane) => dispatch(SelectSettings(next_pane))
        None => ()
      }
    },
    testid="lorca-settings-shell",
  )
}

///|
pub fn marketplace_view(
  model : LorcaModel,
  pal : @theme.SemanticPalette,
  dispatch : (LorcaMsg) -> Unit,
) -> @view.ViewNode[LorcaMsg, @view.NoEnv] {
  let rows : Array[@view.ViewNode[LorcaMsg, @view.NoEnv]] = []
  for item in catalog_items() {
    let iid = item.id
    let installed = model.plugins.any(fn(p) { p.id == iid })
    rows.push(
      @view.hstack(
        testid="catalog-row-\{iid}",
        class="w-full rounded-lg px-3 py-2 items-center justify-between gap-2 \{bg_hex(pal.panel)}",
        [
          @view.vstack(class="flex-1 gap-0.5", [
            @view.label(
              item.name,
              class="text-xs font-semibold \{text_hex(pal.label)}",
            ),
            muted_text(item.blurb, pal),
          ]),
          @components.button(
            if installed {
              "Installed"
            } else {
              "Install"
            },
            size="sm",
            variant=if installed { "secondary" } else { "primary" },
            on_press=fn(_) { dispatch(InstallCatalog(iid)) },
            testid="btn-install-\{iid}",
          ),
        ],
      ),
    )
  }
  @view.vstack(
    testid="marketplace-view",
    class="flex-1 h-full flex-col \{bg_hex(pal.canvas)}",
    [
      @view.vstack(class="w-full px-4 py-3 gap-0.5", [
        @view.label(
          "Marketplace",
          class="text-sm font-bold \{text_hex(pal.label)}",
        ),
        muted_text("Plugins the CLI can install.", pal),
      ]),
      rule_line(pal),
      @view.scroll(class="flex-1 w-full p-4 gap-2", rows),
    ],
  )
}
