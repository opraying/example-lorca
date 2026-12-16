///|
/// Demo workspace seed: 5 bots, 10 chats (including Launch room, 中文, 🚀, and
/// 400-message Window stress), 4 devices, 5 providers, 5 plugins, rules,
/// routines, and marketplace catalog (`example-lorca/src/model/seed.ts` port).

///|
pub const DEFAULT_SEED_TIME_MS : Int64 = 1_764_000_000_000L

///|
pub struct IdGen {
  mut seq : Int32
}

///|
pub fn IdGen::new(start~ : Int32 = 1) -> IdGen {
  { seq: start, }
}

///|
pub fn IdGen::next(self : IdGen, prefix : String) -> String {
  let id = "\{prefix}-\{self.seq}"
  self.seq = self.seq + 1
  id
}

///|
fn seed_msg(
  ids : IdGen,
  author : String,
  text : String,
  at : Int64,
  kind~ : MsgKind = TextKind,
  reply~ : String? = None,
) -> Msg {
  {
    id: ids.next("msg"),
    author,
    kind,
    text,
    at,
    state: Complete,
    phase: None,
    reply,
  }
}

///|
pub fn catalog_items() -> Array[CatalogItem] {
  [
    {
      id: "github",
      name: "GitHub",
      blurb: "Issues, pull requests, code search.",
    },
    { id: "linear", name: "Linear", blurb: "Issues, projects, and cycles.", },
    { id: "sentry", name: "Sentry", blurb: "Errors and performance.", },
    { id: "notion", name: "Notion", blurb: "Pages and databases.", },
  ]
}

///|
pub fn initial_snapshot(
  at~ : Int64 = DEFAULT_SEED_TIME_MS,
  ids~ : IdGen = IdGen::new(),
) -> Snapshot {
  fn mins_ago(m : Int32) -> Int64 {
    at - m.to_int64() * 60_000L
  }

  let bots : Array[Bot] = [
    {
      id: "bot-nova",
      name: "Project Manager · 主人",
      description: "Plans the work, hands it off, and summarizes what came back. 专为人事。",
      accent: Indigo,
      provider: "chatgpt",
      runner: "dev-workbench",
    },
    {
      id: "bot-patch",
      name: "Developer · 个人",
      description: "Implements changes in small diffs and never invents APIs.",
      accent: Blue,
      provider: "deepseek",
      runner: "dev-studio",
    },
    {
      id: "bot-scout",
      name: "Researcher · 仁人",
      description: "Reads the sources before answering and says when it is unsure.",
      accent: Teal,
      provider: "deepseek",
      runner: "dev-studio",
    },
    {
      id: "bot-quill",
      name: "Writer · 文书",
      description: "Writes docs and release notes in short sentences. 中文你好。",
      accent: Pink,
      provider: "anthropic",
      runner: "dev-workbench",
    },
    {
      id: "bot-ember",
      name: "DevOps · 上下",
      description: "Handles deploys and always states the blast radius first.",
      accent: Orange,
      provider: "deepseek",
      runner: "dev-closet",
    },
  ]

  let stress_msgs : Array[Msg] = []
  for i in 0..<400 {
    let turn = i / 2 + 1
    let is_you = i % 2 == 0
    stress_msgs.push(
      seed_msg(
        ids,
        if is_you {
          "you"
        } else {
          "bot-patch"
        },
        if is_you {
          "User #\{turn}: keep the mapped list bounded while scrolling history."
        } else {
          "Dev #\{turn}: client window page — near-top expands older, near-bottom newer."
        },
        mins_ago(60 * 24 * 40 - i * 5),
      ),
    )
  }

  let chats : Array[Chat] = [
    {
      id: "chat-relay",
      kind: Group,
      title: "Launch room",
      description: "Ship the relay launch: TLS, the notes, and Friday's go/no-go.",
      bot_ids: ["bot-nova", "bot-patch", "bot-scout"],
      pinned: true,
      sort_key: 0,
      unread: 0,
      created_at: mins_ago(400),
      messages: [
        seed_msg(
          ids,
          "you",
          "Launch review: Researcher check onboarding, Developer check the site. Project Manager pull it together.",
          mins_ago(14),
        ),
        seed_msg(
          ids,
          "bot-scout",
          "Walked through setup on Linux, Windows, and iPhone. Pairing is clear. One gap: the guide should say your computer runs the bots while you chat from your phone.",
          mins_ago(12),
        ),
        seed_msg(
          ids,
          "bot-patch",
          "Updated the getting-started guide and checked every download link. The site builds cleanly.",
          mins_ago(9),
        ),
        seed_msg(
          ids,
          "bot-nova",
          "The launch checklist is ready:\n\n- Onboarding reviewed on Linux, Windows, and iPhone\n- Website guide updated, links checked\n- Launch copy draft is ready\n\nOnly your final review is left.",
          mins_ago(7),
        ),
        seed_msg(
          ids,
          "you",
          "Great. Keep the announcement as a draft until I've reviewed it.",
          mins_ago(5),
          reply=Some(
            "The launch checklist is ready. Only your final review is left.",
          ),
        ),
        seed_msg(
          ids,
          "bot-nova",
          "Saved in launch/announcement.md. I'll include the checklist in your morning brief.",
          mins_ago(4),
        ),
        seed_msg(
          ids,
          "you",
          "中文你好 — paint check for the Noto fallback atlas.",
          mins_ago(2),
        ),
        seed_msg(
          ids,
          "bot-nova",
          "主人你好。个人文件专为人事、上下主从、今个中文不与世争。",
          mins_ago(1),
        ),
      ],
    },
    {
      id: "chat-zh",
      kind: Group,
      title: "中文",
      description: "个人文件 · 专为人事",
      bot_ids: ["bot-nova", "bot-quill"],
      pinned: false,
      sort_key: 0,
      unread: 1,
      created_at: mins_ago(90),
      messages: [
        seed_msg(ids, "you", "你好、主人。", mins_ago(20)),
        seed_msg(
          ids,
          "bot-quill",
          "中文你好。文书三三两两、万丈上下。",
          mins_ago(18),
        ),
        seed_msg(
          ids,
          "bot-nova",
          "个人文件交了。一丁七不与世争。",
          mins_ago(16),
        ),
      ],
    },
    {
      id: "chat-emoji",
      kind: Dm,
      title: "🚀",
      description: "Emoji avatar paint check",
      bot_ids: ["bot-ember"],
      pinned: false,
      sort_key: 0,
      unread: 0,
      created_at: mins_ago(80),
      messages: [
        seed_msg(
          ids,
          "you",
          "Emoji title should show on the sidebar avatar.",
          mins_ago(15),
        ),
        seed_msg(
          ids,
          "bot-ember",
          "🚀 copy — colour emoji via TEXT_RUN RGBA.",
          mins_ago(14),
        ),
      ],
    },
    {
      id: "chat-nova",
      kind: Dm,
      title: "",
      description: "",
      bot_ids: ["bot-nova"],
      pinned: false,
      sort_key: 0,
      unread: 0,
      created_at: mins_ago(60 * 30),
      messages: [
        seed_msg(
          ids,
          "you",
          "Give me a short launch brief every weekday at 9. Focus on blockers and decisions.",
          mins_ago(192),
        ),
        seed_msg(
          ids,
          "bot-nova",
          "Morning brief runs weekdays at 9:00 AM on Workbench. I'll read our chats and the launch checklist.",
          mins_ago(191),
        ),
        seed_msg(
          ids,
          "system",
          "Routine · Morning brief",
          mins_ago(190),
          kind=NoticeKind,
        ),
        seed_msg(
          ids,
          "bot-nova",
          "Today's focus: the launch. Researcher is reviewing the setup guide. Developer is checking download links. Writer has a first draft.",
          mins_ago(190),
        ),
        seed_msg(
          ids,
          "you",
          "Ask Writer to keep the announcement short and lead with what people can do.",
          mins_ago(36),
        ),
        seed_msg(
          ids,
          "bot-nova",
          "Draft a short launch announcement that leads with what people can do.",
          mins_ago(35),
          kind=HandoffKind,
        ),
        seed_msg(
          ids,
          "bot-nova",
          "Writer has the brief. I'll keep the final draft with the launch checklist.",
          mins_ago(34),
        ),
      ],
    },
    {
      id: "chat-patch",
      kind: Dm,
      title: "",
      description: "",
      bot_ids: ["bot-patch"],
      pinned: false,
      sort_key: 0,
      unread: 2,
      created_at: mins_ago(60 * 26),
      messages: [
        seed_msg(
          ids,
          "you",
          "Check the getting-started page and make sure every download link works.",
          mins_ago(55),
        ),
        seed_msg(
          ids,
          "bot-patch",
          "The Windows and Linux downloads and the CLI install links work. I also checked the docs links.",
          mins_ago(28),
        ),
        seed_msg(
          ids,
          "bot-patch",
          "The website build passes. I've left the changes ready for review.",
          mins_ago(27),
        ),
      ],
    },
    {
      id: "chat-launch",
      kind: Group,
      title: "Launch copy",
      description: "Welcome copy for the setup guide.",
      bot_ids: ["bot-quill", "bot-nova"],
      pinned: false,
      sort_key: 0,
      unread: 0,
      created_at: mins_ago(60 * 52),
      messages: [
        seed_msg(
          ids,
          "you",
          "Writer, write a short welcome for the setup guide. Project Manager, check the first steps.",
          mins_ago(110),
        ),
        seed_msg(
          ids,
          "bot-quill",
          "Meet your first bot. Give it a name and a job, connect your model provider, and send a message.",
          mins_ago(108),
        ),
        seed_msg(
          ids,
          "bot-nova",
          "That covers the first session. The pairing guide follows it.",
          mins_ago(106),
        ),
      ],
    },
    {
      id: "chat-scout",
      kind: Dm,
      title: "",
      description: "",
      bot_ids: ["bot-scout"],
      pinned: false,
      sort_key: 0,
      unread: 1,
      created_at: mins_ago(60 * 24 * 12),
      messages: [
        seed_msg(
          ids,
          "you",
          "Read the setup guide as a new user. What would you want explained sooner?",
          mins_ago(80),
        ),
        seed_msg(
          ids,
          "bot-scout",
          "I'd explain device roles right after pairing: your computer runs the bots, and your phone lets you chat with them.",
          mins_ago(45),
        ),
      ],
    },
    {
      id: "chat-quill",
      kind: Dm,
      title: "",
      description: "",
      bot_ids: ["bot-quill"],
      pinned: false,
      sort_key: 0,
      unread: 0,
      created_at: mins_ago(60 * 24 * 9),
      messages: [
        seed_msg(
          ids,
          "bot-nova",
          "Draft a short launch announcement that leads with what people can do.",
          mins_ago(35),
          kind=HandoffKind,
        ),
        seed_msg(
          ids,
          "bot-quill",
          "Create a team of bots for your everyday work. Give each one a role, bring them into a group chat, and pick up the conversation from your phone. Draft saved to launch/announcement.md.",
          mins_ago(24),
        ),
      ],
    },
    {
      id: "chat-window-stress",
      kind: Dm,
      title: "Window stress",
      description: "Long thread for client windowing (400 msgs). Automated stress: message-window-stress 2k/5k/10k + VL browser 5k reuse.",
      bot_ids: ["bot-patch"],
      pinned: false,
      sort_key: 50,
      unread: 0,
      created_at: mins_ago(60 * 24 * 40),
      messages: stress_msgs,
    },
    {
      id: "chat-ember",
      kind: Dm,
      title: "",
      description: "",
      bot_ids: ["bot-ember"],
      pinned: false,
      sort_key: 0,
      unread: 0,
      created_at: mins_ago(60 * 72),
      messages: [
        seed_msg(
          ids,
          "you",
          "Check the relay health and disk usage when you're back online.",
          mins_ago(60 * 4),
        ),
        seed_msg(
          ids,
          "system",
          "Closet PC is offline. DevOps's turn is queued and will run when that runner reconnects.",
          mins_ago(60 * 3 + 4),
          kind=NoticeKind,
        ),
      ],
    },
  ]

  {
    version: 1,
    prefs: {
      had_identity: true,
      appearance: SystemPref,
      send_on_return: true,
      show_timestamps: true,
      shows_inspector: true,
      sidebar_collapsed: false,
      cli_port: 4863,
      relay_url: "",
      selection: "chat-relay",
    },
    bots,
    devices: [
      {
        id: "dev-workbench",
        name: "Workbench",
        model: "ThinkPad X1 Carbon Gen 13",
        os: "Ubuntu 26.04",
        status: Online,
        here: true,
      },
      {
        id: "dev-studio",
        name: "Studio",
        model: "Mac Studio (M3 Ultra)",
        os: "macOS 27.0",
        status: Online,
        here: false,
      },
      {
        id: "dev-closet",
        name: "Closet PC",
        model: "Desktop",
        os: "Windows 11 25H2",
        status: Offline,
        here: false,
      },
      {
        id: "dev-phone",
        name: "iPhone",
        model: "iPhone 17 Pro",
        os: "iOS 27.0",
        status: Online,
        here: false,
      },
    ],
    providers: [
      {
        kind: "deepseek",
        name: "DeepSeek",
        connected: true,
        detail: "sk-live…4f2c",
      },
      {
        kind: "anthropic",
        name: "Anthropic",
        connected: true,
        detail: "sk-ant…8d1a",
      },
      {
        kind: "opencode",
        name: "OpenCode",
        connected: false,
        detail: "Not connected",
      },
      {
        kind: "chatgpt",
        name: "ChatGPT",
        connected: true,
        detail: "you@lorca.app",
      },
      { kind: "grok", name: "Grok", connected: false, detail: "Not connected", },
    ],
    keys: Map([
      ("deepseek", "sk-live-demo-4f2c"),
      ("anthropic", "sk-ant-demo-8d1a"),
      ("chatgpt", "sk-gpt-demo-lorca"),
    ]),
    plugins: [
      {
        id: "github",
        name: "GitHub",
        description: "Issues, pull requests, and repositories.",
        state: PluginReady,
        detail: "Ready",
        enabled: true,
        tools: [
          {
            name: "search_pull_requests",
            description: "Search pull requests.",
            read_only: true,
          },
          {
            name: "create_issue",
            description: "Open an issue.",
            read_only: false,
          },
        ],
      },
      {
        id: "linear",
        name: "Linear",
        description: "Issues, projects, and cycles.",
        state: PluginNeedsAuth,
        detail: "Sign in",
        enabled: true,
        tools: [],
      },
      {
        id: "filesystem",
        name: "filesystem",
        description: "My notes folder",
        state: PluginReady,
        detail: "Ready",
        enabled: true,
        tools: [
          {
            name: "read_text_file",
            description: "Read a file as text.",
            read_only: true,
          },
          {
            name: "list_directory",
            description: "List a directory.",
            read_only: true,
          },
          {
            name: "write_file",
            description: "Create or overwrite a file.",
            read_only: false,
          },
        ],
      },
      {
        id: "deepwiki",
        name: "deepwiki",
        description: "Remote MCP · mcp.deepwiki.com",
        state: PluginReady,
        detail: "Ready",
        enabled: true,
        tools: [
          {
            name: "read_wiki_structure",
            description: "List documentation topics.",
            read_only: true,
          },
          {
            name: "ask_question",
            description: "Ask about a repository.",
            read_only: true,
          },
        ],
      },
      {
        id: "postgres",
        name: "postgres",
        description: "Restricted local database",
        state: PluginOff,
        detail: "Off",
        enabled: false,
        tools: [],
      },
    ],
    rules: [
      {
        id: "ar-1",
        text: "use GitHub create_issue",
        behavior: Allow,
        tool: "github/create_issue",
      },
      {
        id: "ar-2",
        text: "comment on a pull request",
        behavior: Ask,
        tool: "",
      },
    ],
    routines: [
      {
        id: "rt-brief",
        bot_id: "bot-nova",
        name: "Morning brief",
        prompt: "Read recent messages and post blockers and decisions.",
        schedule: "Weekdays at 9:00 AM",
        enabled: true,
        outcome: "sent",
      },
      {
        id: "rt-checklist",
        bot_id: "bot-nova",
        name: "Launch checklist",
        prompt: "Report new blockers, or PASS when nothing changed.",
        schedule: "Every 2 hours",
        enabled: false,
        outcome: "pass",
      },
    ],
    chats,
    auto_review: true,
    device_id: "dev-workbench",
  }
}
