# Changelog

## 0.22.3

### Added

- Desktop app for Intel Macs. Releases now include an `_x64.dmg` next to the
  Apple Silicon one; `scripts/install-desktop.sh` picks the build for the
  Mac's processor, and the in-app updater follows the same build.

## 0.22.2

### Fixed

- OpenAI model discovery finds common Codex installations outside PATH,
  including NVM and the Codex desktop app's native client, in both headless
  and desktop mode. NVM clients can report their version even when Node is
  absent from the server's inherited PATH.
- Standalone installations use a Codex catalog-version floor of `0.167.2`,
  making newer version-gated models discoverable without installing Codex.
  Discovery still queries each enrolled account separately; model coverage,
  balancing, and failover respect each account's catalog.

## 0.22.1

### Fixed

- OpenAI subscription accounts can opt into one same-account retry when upstream
  rejects `reasoning_effort: none` with `reasoning_effort_not_allowed`. The retry
  uses that account's lowest advertised reasoning level and preserves the model
  and other request settings. Strict behavior remains the default; enable
  `[providers.openai] reasoning_fallback = true` or the desktop Settings toggle.
- Reasoning fallback does not replay output or tool events, retry unrelated
  errors, or repeatedly retry a failed fallback. A failed fallback returns its
  error and tells compatible clients not to retry automatically.
- Successful fallbacks disclose requested and effective effort in
  `airelays.reasoning_fallback` response metadata and traffic logs, including
  the final chat/completion stream chunk. The desktop saves the opt-in choice
  across restarts. See [configuration](docs/configuration.md) for details.

## 0.22.0

### Added

- Desktop: the tray menu has a **Copy Address** submenu listing every URL
  the relay answers at (the local endpoint and each private-network
  address); clicking one copies it to the clipboard and confirms with a
  notification. Wi-Fi or settings changes refresh the list.
- A third access level, **Anyone on the internet**. The relay enforces a new
  `[security] network_scope` setting (`AIRELAYS_NETWORK_SCOPE`,
  `airelays serve --network-scope`): `loopback`, `private` (default: loopback,
  RFC 1918, CGNAT 100.64/10, link-local, IPv6 ULA) or `any`. Clients outside
  the scope get a 403 before rate limits and auth, on every path. `any`
  refuses to start without `require_bearer_auth = true`. The dashboard asks
  for confirmation with an explicit warning (router forwarding, quota
  exposure, plain HTTP without TLS), switches auth to Protected in the same
  change, and disables **Open (no key)** while internet access is on.
  `airelays init --host 0.0.0.0 --network-scope any` configures a headless
  relay for internet use (refused together with `--no-auth`); `airelays
  init`, `airelays status` and `/v1/relay/status` report the scope as
  **Who can connect**, and the suggested serve command carries it. While internet
  access is on, the Connect card and the tray's **Copy Address** submenu
  also list the machine's public address (looked up from api.ipify.org,
  then checkip.amazonaws.com, only in that scope; re-checked every ten
  minutes, a failed lookup after one minute); clients reach it once the
  router forwards the port.
- Desktop: a **Try it** panel beside the Connect card with curl, Python,
  JavaScript/TypeScript and Rust examples for one chat completion against
  the chosen address (Local, LAN or Internet) and the cheapest chat model in
  the catalog (lowest published output price, then input price).
  The key is masked on screen; the panel's Copy button copies the example
  with the real key. The curl example carries no comment lines, so it pastes
  into an interactive zsh unchanged. The Internet note explains port
  forwarding and NAT loopback when the public address refuses connections.
- Models: `/v1/models` carries `airelays.pricing` (input, cached input and
  output USD per 1M tokens, source and date) from a small static table of
  the providers' published API list prices; `airelays models` prints it.
  Subscription requests are not billed per token, so the price is only a
  relative cost indicator; models without a published price carry `null`.
- An agent skill, [`skills/airelays`](skills/airelays/SKILL.md), teaches AI
  agents to install, run and call the relay (see "For AI agents" in the
  README).

### Changed

- Desktop: on macOS and Windows, left click on the tray icon always opens
  the dashboard and right click opens the menu, including on macOS 27.
  A window brought forward by a tray click
  is no longer hidden by the blur that click causes. Linux keeps the
  AppIndicator behavior: every click opens the menu, which starts with
  **Open Dashboard**.
- Desktop: the Models tab is one table per provider with Model, Accounts
  (coverage bar), Reasoning (default mode highlighted), Structured output,
  Cost / 1M and Notes columns; rows are keyboard navigable and the table
  fits the 760 px minimum width.
- Desktop: in Traffic, a selected request stays selected and readable while
  new requests arrive: its detail is rewritten only when its content changes,
  the table keeps its scroll position, and a request that leaves the recent
  list keeps its cached detail with a note. The detail card has a hover copy
  button.
- Desktop: `set_network_exposure` is replaced by `set_network_scope`
  (`loopback` / `private` / `any`); the old command remains as a shim.
  Settings files without `networkScope` load as `private`.

## 0.21.0

### Added

- Two multi-account routing strategies for the OpenAI pool (`[providers.openai]
  balance`, env `AIRELAYS_OPENAI_BALANCE`, desktop Settings): `weighted` serves
  every account in proportion to its remaining capacity (100 minus the used
  percent of its longest usage window; 50% left against 100% left gives 1:2,
  equal capacity 1:1; smooth weighted round-robin, no randomness; a missing or
  stale usage signal counts as full capacity), and `ping_pong` visits each
  eligible account once in pool order and starts over. `balanced`,
  `round_robin` and `ordered` are unchanged. The Claude pool accepts both names
  and maps `ping_pong` to its turn-taking and `weighted` to its capacity ranking.
- `airelays serve --balance <strategy>` selects the OpenAI routing strategy for one
  server process, over the config file and `AIRELAYS_OPENAI_BALANCE`.
- Live strategy switch: `GET`/`PUT /v1/relay/balance` and `airelays balance
  [strategy] [--provider claude]` change the running relay's routing for the next
  request, no restart (runtime only; the config file still decides the next start).
- Desktop: the account-balancing selects in Settings apply to the running relay
  immediately through the new `get_balance`/`set_balance` commands; Save still
  records the choice for the next launch.

## 0.20.0

### Added

- OpenAI usage resets ("Redeem reset" in Codex) are visible and redeemable
  from AIRelays. `GET /v1/relay/accounts/resets` lists each account's reset
  credits with their title, who granted them, grant and expiry times, and
  whether the upstream would apply one now (`redeemable_now`, from the usage
  report's `applicable_available_count`). `POST /v1/relay/accounts/resets/redeem`
  spends one (the account must be named when several are enrolled; optional
  `credit_id`; idempotent `redeem_request_id`), reports the upstream outcome
  verbatim (`reset`, `nothing_to_reset`, `no_credit`, `already_redeemed`) and
  re-reads the account's usage so a lifted limit returns it to rotation at
  once. CLI: `airelays accounts resets`, `airelays accounts redeem <email>`
  (asks first; `--yes`, `--credit`, `--json`). Desktop: an account holding a
  reset shows **N usage reset available** under its bars with its expiry and
  a **Redeem now** button behind a confirmation dialog.
- `rate_limit_reset_credits` in the normalized subscription status keeps only
  integer counts (`available_count`, `applicable_available_count`).

## 0.19.0

### Added

- Desktop: an **About** page with the installed version, the author and
  contact address, and links to the documentation, changelog, issue
  tracker, source code, license, and disclaimer. It checks GitHub Releases
  for a newer version and shows its release notes.
- Desktop: one-click updates from the About page. AIRelays closes, installs
  the new release with the same installer as the one-line install (pinned
  to the release's published SHA-256), and reopens. Accounts and settings
  are kept; if the install fails, the current version reopens and says why.
  Available for copies installed by the one-line installers.
- Installers: `AIRELAYS_SHA256` requires a specific SHA-256 for the
  download, including when the GitHub API is unavailable.

### Changed

- Claude models follow the relay's listener like every other model: a
  relay bound to your network (the desktop's "Devices on my network")
  serves Claude to your network too, under the same API-key setting.
  Previously the Claude runtime required a loopback listener and the
  desktop app paused it in network mode. `trust_x_forwarded_for` still
  turns the Claude runtime off.
- The Windows installer stops only the AIRelays app it is replacing, not
  every running copy.

### Fixed

- Windows desktop app (0.17.1 and 0.18.0): the relay starts again, and
  OpenAI sign-in no longer fails with
  `ModuleNotFoundError: No module named 'threading'`. The embedded Python
  runtime is complete on Windows. Reinstall with the
  PowerShell installer; accounts and settings are kept.
- Desktop installers are checked before release: every platform's embedded
  runtime must import the whole relay and run `airelays --help`.

## 0.18.0

### Added

- Image generation and edits on the ChatGPT subscription: `POST
  /v1/images/generations` and `POST /v1/images/edits` serve `gpt-image-2`
  (listed in `/v1/models`) with OpenAI's parameters. `prompt`, `background`
  and `moderation` are checked locally and forwarded; `quality` and `size`
  are forwarded but the service picks its own, and they are listed in
  `x-airelays-ignored-parameters` whenever the rendered image differs
  (the response reports the rendered `size` and `quality`); `n` produces
  one upstream image per count; `stream: true` answers with
  `image_generation.completed` / `image_edit.completed` events; parameters
  the upstream does not apply (`output_format`, `output_compression`,
  `partial_images`, `response_format`, `style`, `user`,
  `safety_identifier`, `input_fidelity`) are dropped and listed in
  `x-airelays-ignored-parameters`; `mask` is refused with `422`. Edits
  accept OpenAI's multipart form or a JSON body with data URLs and local
  `file_id`s. Image variations stay `501`.
- The image-generation quota (a separate 24-hour upstream window) is
  tracked per account: `rate_limits.image_generation` in
  `/v1/subscription/status`, `image_usage` in `/v1/relay/status`, an
  **Images · 24h window** bar and the relay's image count in the desktop,
  and the new `airelays usage` command. Readings come from image responses
  and from a free prompt-less probe (`[providers.openai] image_usage_probe`,
  on by default). An exhausted image quota benches an account for images
  only; text requests keep flowing.
- `[providers.openai] image_timeout_seconds` (default 300) bounds each
  upstream image call.
- Docs: two images generated through the relay with their requests
  (`docs/api.md`), one of them illustrating AIRelays in the README.

### Changed

- `/v1/models` lists `gpt-image-2`; every model's `airelays.capabilities`
  gains `routes.images` and `image_generation`, and `tool_calls` and
  `inputs` are reported per model.

## 0.17.1

### Fixed

- Desktop: opening AIRelays while it is already running (a second click, or
  the login item starting it again) no longer creates a second tray icon; it
  brings the running app's dashboard to the front.
- One relay per data directory: a second `airelays serve` using the same data
  directory exits with "Another AIRelays relay is already running … (pid N)"
  (exit status 75) instead of competing for the same accounts, uploads and
  logs. The desktop app reports this with one notification and does not
  retry. A login-item launch while the app already runs stays in the
  background.
- Claude `/v1/responses` accepts the default values many clients send
  (`background: false`, `previous_response_id: null`, `prompt: null`); only
  a requested feature is refused.
- Claude conversations on `/v1/chat/completions` send the request's messages
  exactly as given (for example an image's `detail`); content a conversation
  cannot store is refused with `422` instead of being dropped.
- Claude `/v1/responses`: log probabilities (`top_logprobs`, or
  `message.output_text.logprobs` in `include`) are refused with `422`; other
  `include` values and `text.verbosity` are listed in
  `x-airelays-ignored-parameters`; a `function_call_output` given as text
  parts is accepted; `parallel_tool_calls` is always a boolean in the
  response.
- Tool results on Claude models (`role: "tool"` messages and
  `function_call_output`) must be text: image or file parts are refused with
  `422` instead of being dropped.
- Errors that arrive after a stream started carry the OpenAI error `type`
  (`rate_limit_error`, `server_error`, …); a Claude `response.failed` event
  uses the Responses error codes (`rate_limit_exceeded`, `server_error`).
- `/v1/responses` without a `model` returns `422`. Conversation `metadata`
  is checked (at most 16 string values), and validation errors name the
  offending field in `param`.
- `conversation` accepts the object form (`{"id": "conv_…"}`) on every route
  that supports conversations; an empty id is refused with `422`.

## 0.17.0

### Added

- Claude models on `/v1/responses`: the same request and response shapes as
  GPT models, streamed or not, including function tools, `text.format`
  (`json_schema`, `json_object`), `reasoning.effort` and `conversation`.
- Images on Claude models: PNG, JPEG, GIF and WebP as data URLs, http(s)
  URLs or local `file_id`s, anywhere in a user message (including earlier
  turns).
- Files on Claude models: PDFs and UTF-8 text files as `file` parts
  (`file_data` or a local `file_id` from `POST /v1/files`).
- Conversations on Claude models (chat completions and `/v1/responses`); a
  conversation can continue across models and runtimes.
- Tool calls on Claude models: Claude decides which of your function tools to
  call and the calls come back as OpenAI `tool_calls`; your application runs
  them, as with GPT models. AIRelays never runs a tool: the CLI's built-in
  tools are off, your tools reach it only as descriptions behind a helper that
  executes nothing, every call is denied before execution, the run stops at
  the call, and a request stops if the CLI ever offers a tool AIRelays did not
  define. Forced calls, `parallel_tool_calls: false` and non-function tools
  are refused with a clear 422; `strict: true` tools run non-strict (Claude
  has no strict tool mode) and are listed in `x-airelays-ignored-parameters`.
  A request whose tools the CLI could not load fails clearly instead of
  answering without them.
- `/v1/models` lists each model's `capabilities.tool_calls` and
  `capabilities.inputs`.
- Output-token limits are honoured on both account types:
  `max_completion_tokens`, `max_tokens` and `max_output_tokens` are enforced
  by the GPT upstream (minimum 16), and a Claude run stops at the limit. A cut
  answer reports `finish_reason: "length"`.
- `/v1/files` and `/v1/conversations` work when only Claude accounts are
  configured.
- New [Capabilities](docs/capabilities.md) page: what works on GPT models and
  on Claude models, side by side.

### Changed

- Images are checked the same way on both runtimes before any upstream call:
  an image that is not a readable PNG, JPEG, GIF or WebP returns 422 (a wrong
  declared type is corrected). GPT models also accept the `image_url` string
  shorthand some clients send.
- Every Claude request now uses the CLI's structured input and output, so one
  run carries text, images, documents and tool calls; non-streaming requests
  read the same stream.

### Compatibility

- Claude requests with `tools`, images, files or `conversation`, previously
  refused with 422, now succeed.
- Requests that set an output-token limit now get answers cut at that limit
  (previously the limit was dropped and listed in
  `x-airelays-ignored-parameters`). On GPT models, values below 16 return the
  upstream's 400.

## 0.16.2

### Fixed

- `/v1/chat/completions` and `/v1/completions` report `usage` in OpenAI's Chat
  Completions shape (`prompt_tokens`, `completion_tokens`, `total_tokens`,
  `prompt_tokens_details`, `completion_tokens_details`). The OpenAI runtime
  previously passed the Responses API names (`input_tokens`, `output_tokens`)
  and an `attribution` block through, so clients reading the standard names
  found no `prompt_tokens` or `completion_tokens`. `/v1/responses` is
  unchanged.
- Claude: `prompt_tokens` counts every prompt token, including the prompt
  cache reads and writes the Claude CLI reports separately
  (`prompt_tokens_details.cached_tokens` and `cache_write_tokens` break them
  out). Missing usage is omitted instead of reported as zeros.
- Streaming with `stream_options.include_usage` follows the spec on both
  runtimes and both routes: chunks carry `"usage": null`, and the final usage
  chunk has an empty `choices` list. `/v1/completions` streams now honour
  `include_usage`.
- A truncated non-streaming response reports `finish_reason: "length"`, like
  the streaming path; output stopped by the provider's content filter or a
  Claude refusal reports `content_filter`, and OpenAI refusals are returned
  in `message.refusal` / `delta.refusal` instead of an empty answer.
- Every error uses OpenAI's error object (`{"error": {message, type, param,
  code}}`, with a `detail` copy); unknown models return 404
  `model_not_found`; quota rejections carry `Retry-After`; a Claude CLI that
  is not signed in returns 503 instead of 401.
- Claude streams start only after the CLI produces output, so quota,
  sign-in and launch failures arrive as HTTP errors clients can retry,
  not as errors inside a 200 stream.
- Chat responses include the required `choices[].logprobs` and
  `message.refusal` fields (null), and `created` is always an integer.
- `stop`, `logprobs`, `top_logprobs` and `logit_bias` on chat and
  completions were silently ignored (or, for `stop` on completions, failed
  upstream); non-empty values are now rejected with a clear 422 on both
  runtimes. `seed` is stripped and listed in
  `x-airelays-ignored-parameters`.
- `stream_options` sent without `stream: true` is dropped and listed in
  `x-airelays-ignored-parameters`.
- Conversations keep their whole history: every turn on `/v1/responses`,
  `/v1/chat/completions` and `/v1/completions` now sees the conversation's
  earlier turns, not only its initial items, and a `tool` message may answer
  a call from an earlier turn. Conversations store local files as `file_id`
  references rather than file contents. Conversation deletes return
  `object: "conversation.deleted"`.
- The standard tool-call loop works: assistant messages sent back with
  `content: null` and `tool_calls` (as OpenAI SDKs send them) are accepted.
- `GET /v1/files` supports `after`, `limit`, `order` and `purpose` and
  returns `first_id`, `last_id` and `has_more`, so SDK auto-pagination ends,
  even while deleting files. Uploads read `purpose` from the form field the
  SDKs send and reject unknown purposes and `expires_after`.
- New `GET /v1/models/{model}`.
- Chat accepts OpenAI's `file` content parts (`{"type": "file", "file":
  {...}}`) and `tool_choice` of type `allowed_tools`, and forwards
  `verbosity` and `prompt_cache_key` to OpenAI models.
- The deprecated `functions` interface works end to end: replies carry
  `message.function_call` with `finish_reason: "function_call"`, and
  `role: "function"` messages are accepted.
- Parameters AIRelays does not recognize on chat and completions are
  listed in `x-airelays-ignored-parameters` (percent-encoded) instead of
  being dropped silently; parameters sent as `null` are not listed.
  `web_search_options` and `moderation` are rejected with a 422.
  The Claude runtime accepts the same default values as the OpenAI runtime
  (`best_of: 1`, `modalities: ["text"]`, empty `suffix`).
- `json_schema` response formats are rewritten to strict-mode form only
  when `strict: true`; other schemas are forwarded unchanged with
  `strict: false`, OpenAI's default (the upstream otherwise assumed strict
  mode and rejected them). Chat function tools likewise run non-strict
  unless `function.strict` is `true`.
- Upstream quota errors carry `Retry-After`, 501 responses tell OpenAI SDKs
  not to retry, and every response has an `x-request-id` header.
- `response_format: {"type": "json_object"}` works on GPT models (native JSON
  mode; the messages, including the system prompt, must mention JSON, as on
  OpenAI) and is listed in
  `/v1/models` under `airelays.structured_output`.
- Claude `json_object` answers are correct: some models answered an empty
  `{}` or turned every value into a string. JSON mode on Claude now asks for
  one JSON object and checks the answer (502 `invalid_json_output` if it is
  not one); `json_schema` keeps the CLI's native enforcement.
- Claude requests without a system message no longer carry the Claude CLI's
  built-in agent prompt (about 3,000 tokens per request); a minimal system
  prompt is sent instead, so short requests cost far fewer prompt tokens.
- Claude failures no longer take accounts out of rotation by mistake. A
  request error (bad image, unreachable URL) pauses nothing; a model one
  account cannot serve pauses only that model on that account; a revoked
  sign-in marks the account as needing a new sign-in instead of retrying it
  every few minutes. Login-like CLI messages are checked against Anthropic
  (live usage, no inference) before an account is blamed, and the status the
  CLI reports decides the category, never a number quoted in the message. Error messages say which case applies, list
  each account's state, and give the command to run or the time to wait.
- Streamed Claude requests now record their token usage in the traffic log,
  so the dashboard's traffic view shows it.
- Windows: file uploads (`POST /v1/files`) no longer fail while moving the
  uploaded file into storage.
- Windows with Python 3.11 or 3.12: OpenAI requests sent in quick succession
  rotate across accounts as configured, and usage checks release benched
  accounts reliably.

### Compatibility

- Unknown models return 404 (was 422). Requests that set `stop`,
  `logprobs`, `top_logprobs`, `logit_bias`, `web_search_options` or
  `moderation` now fail instead of silently ignoring them.
- `json_schema` formats without `strict: true` now run in non-strict mode,
  as on OpenAI, and are no longer rewritten, so optional properties stay
  optional. Send `strict: true` for strict-mode enforcement.
- Claude requests without a system message now run with a minimal system
  prompt instead of the Claude CLI's agent prompt; add your own system
  message if you relied on that persona.
- Conversation objects no longer include `seed_items`. The deprecated
  `functions` cannot be combined with `conversation`.
- Clients that read `input_tokens`/`output_tokens` from chat or completions
  responses must read `prompt_tokens`/`completion_tokens`. Claude
  `prompt_tokens` values are larger than before because cached prompt tokens
  are now counted.
- Desktop installers were not published for 0.16.1; 0.16.2 is the first
  desktop release with the 0.16.1 changes below.

## 0.16.1

### Changed

- OpenAI sign-ins, the relay token and the Claude setup token are stored the
  same way on macOS, Linux and Windows: owner-only files in the data
  directory, replaced atomically. AIRelays no longer uses the OS keychain,
  Credential Manager or Secret Service, so it never shows a keychain prompt
  and a locked keyring can no longer stall the relay. The `storage` setting
  and `--auth-storage` are accepted for compatibility; every value means
  `file`. The desktop **Login storage** setting is removed.
- Concurrent token refreshes from the tray relay, CLI commands and `doctor`
  are serialized, so a rotating OpenAI refresh token is never spent twice.
- The data and logs directories are owner-only on macOS and Linux; traffic
  logs, which can contain prompts and responses, are no longer readable by
  other local users.
- One launcher starts every `claude` process. It finds `claude` on PATH and in
  the usual install locations without pinning a versioned path, and accepts
  `[providers.claude].command` (or `AIRELAYS_CLAUDE_COMMAND`) for a full
  argv. `airelays doctor` and `airelays status` show the CLI path in use.
- System prompts are passed to `claude` through a private file when the CLI
  supports it, keeping them out of the process list; requests that exceed the
  OS command-line limit return `413`.
- The desktop app runs its bundled Python isolated from user site-packages and
  `PYTHON*` settings, and AppImage variables no longer leak into child
  processes such as the browser opened for sign-in.

### Fixed

- Windows: OpenAI sign-in no longer fails while saving credentials.
- Windows: `airelays init` writes a config file that later commands can read
  when paths contain backslashes.
- Windows: `claude` children receive the system variables they need, start
  without console windows, and npm `.cmd` shims are refused with guidance
  instead of running through `cmd.exe`.
- macOS: the downloaded desktop app has a valid signature, so it no longer
  reports as damaged; open it once through **Privacy & Security → Open
  Anyway**.
- Claude status checks no longer block the relay while the CLI starts, and a
  slow check no longer reports the CLI as not installed.

### Compatibility

- OpenAI accounts that 0.16.0 or earlier kept in the OS keychain need one new
  sign-in (`airelays login` or **Sign in** in the desktop).
  `airelays doctor` lists the accounts it can identify.
- On Windows, keep the data directory inside your user profile, whose
  permissions protect the credential files.

## 0.16.0

### Changed

- Claude routes only through accounts AIRelays owns: profiles added with
  `airelays claude login` (desktop **Sign in** / **Add account** → "In a
  browser") and an optional setup token stored with `airelays claude set-token`
  ("With a token"), shown as `default`. The personal Claude Code sign-in
  (`~/.claude`), an inherited `CLAUDE_CONFIG_DIR`, and an inherited
  `CLAUDE_CODE_OAUTH_TOKEN` are no longer used; `airelays doctor` reports an
  ignored `CLAUDE_CODE_OAUTH_TOKEN`.
- The setup-token account runs in its own relay-owned Claude Code
  configuration (`<data_dir>/claude/token/config`) and is inference-only:
  Claude reports no usage or email for setup tokens, so it has no usage bars
  and is not deduplicated against browser accounts.
- `airelays claude logout ACCOUNT` signs out only that AIRelays profile;
  `airelays claude logout default` only deletes the stored setup token.
- With no Claude account connected, `claude:*` requests return 503
  `provider_auth_error` and `/v1/models` lists no Claude models.
- Claude usage comes from Claude Code's SDK `get_usage` control request inside
  each profile (no prompt, inference, or quota). AIRelays no longer reads Claude
  credentials or calls the usage endpoint directly. Readings refresh at startup
  and every five minutes, which also keeps idle profiles signed in. Requires a
  Claude Code version with `get_usage` (verified with 2.1.292+); older versions
  report `cli_unsupported` without affecting requests.
- A failed reading keeps the last good one, marked stale with its age and a
  `stale_reason` (`usage_unavailable`, `nonessential_traffic_disabled`,
  `cli_unsupported`, `cli_failed`). Failures back off 5 → 10 → 20 → 40 → 60
  minutes, persisted across restarts. Stale readings never unblock or rank an
  account.
- API: Claude `all_accounts=true` entries for the setup-token account carry
  `usage_unsupported` instead of `status`, and `account=default` returns 422
  `unsupported_for_provider`. In relay status, `oauth_token_source` is
  `profile` or `file` (no longer `env`), `managed_profile` is `false` for the
  setup-token account, and `served_by` is removed.
- Claude Code processes run with an explicit environment, their profile's
  `CLAUDE_CONFIG_DIR`, and a relay-owned working directory, and are ended
  gracefully (stdin closed or SIGTERM before SIGKILL) so an in-progress token
  refresh can finish.

### Fixed

- Claude usage meters no longer freeze for accounts that serve no requests.
  Stale readings appear dimmed in the desktop, with their age and the reason a
  live reading is unavailable.
- A signed-out Claude profile is reported as needing sign-in, not as signed in
  to a different account.
- A subscription no longer disappears when the personal Claude Code login
  switches accounts.
- Signing out in AIRelays no longer signs out Claude Code.
- Stale scoped (per-model) Claude limits are no longer shown as current.

### Compatibility

- Breaking: installs whose only Claude account was the personal Claude Code
  sign-in, an inherited `CLAUDE_CONFIG_DIR`, or an exported
  `CLAUDE_CODE_OAUTH_TOKEN` must connect an account once with
  `airelays claude login` (desktop **Sign in**), or `airelays claude set-token`
  for a setup token. Refresh tokens rotate, so AIRelays cannot copy the
  personal sign-in. Profiles already enrolled keep working unchanged.

## 0.15.0

### Added

- Multiple Claude subscription accounts through isolated Claude Code profiles.
  Use `airelays claude login` or the desktop's **Add account**, inspect accounts
  with `airelays claude accounts`, and renew or sign out individual profiles.
- Claude account selection by remaining quota, with round-robin and ordered
  options, per-account concurrency, model-specific usage checks, cooldowns,
  and failover before response content reaches the client.
- Per-account Claude usage and readiness in the API and desktop dashboard.

### Changed

- Stronger OpenAI and Anthropic section headings in the desktop dashboard.
  Account details open from **?** beside each name, replacing the separate
  **more** row; supports hover, click, and keyboard access.
- Card headings share the Overview heading size. **Connect Your App** includes
  authentication and network access controls, replacing the separate Access card.
- The dashboard hides when it loses focus, preserving the running relay and
  unsaved edits. Left-click the tray icon to reopen it on macOS and Windows;
  right-click opens the control menu. **Open Dashboard** remains available
  from the tray menu on all platforms.

### Fixed

- Shared CLI options such as `--config`, `--data-dir`, and `--auth-storage`
  retain their values when placed before commands or nested Claude commands.

### Compatibility

- Existing CLI and stored-token sign-ins remain the `default` account. Global
  tokens do not override browser-added profiles. With multiple accounts,
  `airelays claude logout` requires a target or `--all`; signing out `default`
  also signs out other tools using that CLI profile.

## 0.14.1

### Added

- One-line installers. `scripts/install-desktop.sh` (macOS Apple Silicon, Linux x86_64) and `scripts/install-desktop.ps1` (Windows x64) install or update the desktop app from the newest GitHub Release, verify its published SHA-256 digest, and need no sudo, admin rights, Python, or Node. `scripts/install-headless.sh` installs the `airelays` relay and CLI from PyPI into an isolated environment (uv or a Python 3.11+ virtualenv). All three accept `AIRELAYS_VERSION` to pin a release. See the README's Install section.

### Fixed

- The desktop tray icon pulses within about a quarter second of each served request, and bursts stay visible until a second after the last one. Activity polling uses a lightweight `GET /v1/relay/status?activity_only=true` that requires the same authentication as full status but does not count as a request, consume rate-limit quota, or occupy a concurrency slot.

### Changed

- Disclaimer and FAQ wording on intended use and provider terms were clarified.

## 0.14.0

### Added

- Automatic traffic-log retention: 7 days and 1 GiB total by default, with hourly/50 MiB rotation. Cleanup runs at startup and while idle. Oversized records are explicitly marked as omitted, and storage failures are reported without failing relay requests.
- Live `GET`/`PUT /v1/relay/logging`, offline-capable `airelays logs`, and tray Settings controls with week/month presets, custom limits, usage, and cleanup errors. The shared saved policy survives desktop config regeneration and requires no restart.

### Upgrade notes

- Retention applies to existing traffic logs on the first upgraded start. Eligible files are permanently deleted; archive any history you need beforehand. Console output, uploads and stored conversations are outside this policy.

## 0.13.1

### Fixed

- OpenAI models are the union of enrolled account catalogs. Requests, conversation affinity, and failover use only the subset listing the requested model, including during cooldowns. A failed primary catalog no longer hides other accounts' models.
- The Models tab reports account coverage and upstream-hidden catalog entries without guessing their underlying model identity.
- Claude usage includes modern scoped limits such as Fable's weekly allowance, independently of all-model limits, plus usage-credit status and correctly scaled monetary details.
- Usage snapshots retain their fetch timestamps; Overview refreshes every five minutes and updates reset countdowns from absolute times. Unknown and expired percentages are not displayed as zero usage.
- OpenAI usage preserves model availability and distinguishes available limit-reset credits from credits usable right now.

## 0.13.0

### Added

- Automatic OpenAI catalog client-version discovery follows the installed Codex CLI, with a tested version floor for standalone installations. Existing `0.124.0` settings migrate to automatic behavior, allowing version-gated models such as `gpt-6-astra` and `gpt-5.6-luna` to appear without adding model-name overrides. Other explicit version pins remain supported.
- Claude model discovery reads the installed CLI's catalog and alias resolutions without generating text. Discovered aliases and concrete ids are available for requests; the desktop Models tab and `airelays models` show the reported model behind each alias, including Fable 5.1 when selected by the CLI.
- `GET /v1/models?refresh=true` reloads provider catalogs. The desktop Refresh button bypasses the caches, and the Models tab reloads automatically every five minutes while the relay is reachable.

### Changed

- Model records publish provider-reported reasoning modes and defaults where available, plus discovery source, display name, and concrete Claude alias resolution. Configured overrides remain supported and are identified separately from catalog-discovered models. New installations default to an empty OpenAI `extra_models` list.

### Fixed

- Refresh invalidates every OpenAI account's catalog cache. An empty shared model intersection is returned as empty, and a zero catalog TTL also disables per-account model caching.
- Models rows wrap long ids and alias details to fit the available width.

## 0.12.5

### Fixed

- An OpenAI account whose stored sign-in was invalidated upstream (`refresh_token_invalidated`) no longer shows a "Ready" badge next to a bare "Usage unavailable" note in the desktop accounts card. The usage probe's verdict now outranks the credentials-on-disk readiness flags: the badge reads "Sign-in expired", the note says what happened, and the badge sits next to a one-click "Sign in again" button that launches the standard OpenAI sign-in — the relay refreshes the matching account slot in place, so no sign-out is needed first. The raw upstream error stays in the tooltip.

### Changed

- `GET /v1/subscription/status?all_accounts=true` now always answers the list shape, one entry per account, with a per-account `error` when a probe fails. Previously a lone enrolled account folded to the bare single-account shape, so its probe failure became a whole-request 503 and single-account installs had no way to see why usage was missing (found by adversarial review). Callers that request `all_accounts=true` with one enrolled account now receive `{"object": "subscription_status_list", "accounts": [...]}` instead of the bare status object.

### Added

- The desktop accounts card now surfaces everything the normalized usage payload reports: the code-review quota renders as its own labeled bar (it was previously dropped), bar details carry the absolute reset time next to the countdown, and the per-account "more" panel lists per-window reset timestamps, credits, spend control, limit-reset credits, and the snapshot time above the existing per-model token table. The panel flips downward when there is no room above the row.

## 0.12.4

### Fixed

- Multi-account OpenAI model admission no longer serves a stale `/v1/models` snapshot after the enrolled account set changes. The local model-catalog cache key now follows the current OpenAI account pool, so adding, removing, or reauthenticating a secondary account invalidates the cached catalog before AIRelays decides whether to forward a model id upstream.
- Added a regression test for the account-pool topology change case, covering the failure mode where a model was valid for one account set, then should become locally rejected after a second authenticated account narrows the shared model intersection.

## 0.12.3

### Fixed

- Cursor and Codex custom-endpoint compatibility is now complete across the remaining OpenAI routes. AIRelays strips unsupported caller identity fields (`user`, `safety_identifier`) before the upstream `/responses` call on `/v1/responses`, `/v1/chat/completions`, and `/v1/completions`, so Cursor-style requests no longer fail upstream with `Unsupported parameter: user`.
- OpenAI model admission now uses the live ChatGPT/Codex model catalog when it is available. If a requested model id is absent from the catalog and not explicitly configured under `[providers.openai].extra_models`, AIRelays rejects it locally with a clear `422` and `/v1/models` guidance instead of forwarding it upstream and failing late with account-scoped unsupported-model errors.
- Added route-level regression coverage for the shared OpenAI admission path, including `/v1/responses`, `/v1/chat/completions`, `/v1/completions`, configured extra-model bypasses, and the required fallback behavior when the upstream model catalog is temporarily unavailable.

## 0.12.2

### Fixed

- Cursor custom-endpoint compatibility on `/v1/chat/completions`. AIRelays now accepts both malformed Cursor request families publicly reported in 2026: full Responses-style bodies sent to the chat route, and flat Responses-style `custom` tools / tool choices / assistant tool calls such as `ApplyPatch`. These requests are normalized locally, sent upstream in the canonical Responses shape, and upstream `custom_tool_call` items are translated back into chat-completions `tool_calls` on both streaming and non-streaming responses. Tool-only streamed turns now emit the initial `role: "assistant"` chunk that strict chat-stream consumers expect.
- Chat tool-route hardening. `/no-tools/v1/chat/completions` now rejects non-`none` `tool_choice` values instead of forwarding them upstream, and `role:"tool"` messages must reference a preceding assistant tool call in the same request. AIRelays no longer guesses a function-tool output type for orphaned tool results; malformed transcripts fail loudly instead of silently shifting semantics.
- Cursor-facing docs now state exactly what AIRelays normalizes on the chat route, how to verify it in traffic logs, and which malformed payloads are still rejected by design.

## 0.12.1

### Fixed

- Deterministic upstream client errors no longer trigger account rotation, benching, or backoff retries. An in-stream `invalid_request_error` (e.g. "Your input exceeds the context window of this model") was previously classified with everything non-quota as a retriable 502, so one unacceptable request could be retried across every account and several backoff rounds — multiplying paid upstream calls — before answering with a misleading account-limits error. Stream failures are now classified once, in `failure_backend_error`, into three classes: quota/rate-limit vocabulary → `429` (bench + failover, unchanged); `invalid_request_error` type, request-shape codes, or a `param`-bearing error → `400` surfaced immediately with the upstream `type`/`code`/`message`/`param` passed through verbatim, after exactly one upstream call; anything unknown → `502` (short bench + failover + retry, deliberately kept for genuine upstream bad windows). All OpenAI lanes (non-streaming collect, streaming chat/completions, `/v1/responses` passthrough) share that single classifier.
- "All N OpenAI accounts are at their limits (earliest retry in Xs)" is now only claimed when every account is benched by limit-class evidence (an explicit quota rejection or the upstream usage report). Benches carry their evidence kind (`quota` / `auth` / `transient`); rounds of transient 5xx failures answer "All N OpenAI accounts failed for this request" with the last upstream error, and `resets_in_seconds` is only advertised on all-quota rounds, where the horizon is authoritative. Account statuses expose the bench kind as `limited_kind`.
- The traffic log no longer scrubs upstream error codes. The blanket `code` redaction (meant for OAuth authorization codes) also hit `error.code` inside error objects, logging `"code": "[REDACTED]"` where the diagnostic vocabulary belongs. Redaction of `code` is now scoped: kept readable inside error objects (under an `error` key, or alongside a `message` sibling), still scrubbed everywhere else (OAuth callbacks, token exchanges). Client-visible response bodies were never affected — redaction always ran at log-serialization time only.

## 0.12.0

### Added

- Automatic retry with exponential backoff for failed upstream OpenAI calls. A failed call is retried 3 times by default, waiting 5s, 20s, then 60s, and each retry re-runs the full account-pool failover pass, so a transient upstream disruption resolves without the client seeing an error; a request that keeps failing returns the real error. Configure with `retry_attempts` and `retry_backoff_seconds` (`[providers.openai]`; env `AIRELAYS_OPENAI_RETRY_ATTEMPTS` / `AIRELAYS_OPENAI_RETRY_BACKOFF_SECONDS`; desktop Settings → Providers). `0` disables retrying, and a schedule shorter than the attempt count repeats its last delay. Retries run only while no response byte has reached the client — non-streaming requests and the pre-header phase of streaming ones. Retries that cannot succeed are skipped: a quota error whose reset lies beyond the remaining backoff budget returns immediately, and a disconnected client stops the loop. Retries appear in the traffic log as `retry_backoff` records; deliberately skipped retries as `retry_skipped`.

### Fixed

- Upstream failures surface as OpenAI-shaped errors instead of empty successes. A ChatGPT-backend stream that ends in `response.failed`/`error` events, or closes without completing, previously produced an HTTP 200 with `content: null` and no usage on the non-streaming routes; it now returns `{"error": {...}}` JSON with the real HTTP status and the upstream's own code and message — 429 for quota errors (including `resets_in_seconds`, and the earliest account recovery when every enrolled account is at its limit), 502 otherwise. Clients reading FastAPI's default envelope keep working: the body carries a `detail` string alongside the `error` object.
- Streaming failures are signaled, not truncated. On `/v1/chat/completions` and `/v1/completions`, a failure after streaming started emits an OpenAI-style in-band `data: {"error": ...}` event and ends the stream without `[DONE]`; a stream that ends with no terminal event emits an `incomplete_stream` error event; `response.incomplete` terminals finish with `finish_reason: "length"` and `[DONE]`. On `/v1/responses`, upstream failure events pass through verbatim and transport failures surface as an in-band `error` event. All three streaming lanes contact the upstream before committing SSE headers, so a stream that fails before its first event returns a real HTTP status and participates in automatic retry.
- The account pool benches and fails over on in-stream failure events for streaming requests, matching the non-streaming path. Events that precede model output are buffered until the stream proves healthy, so a stream that fails before any content moves to the next account transparently; conversation stickiness only pins to accounts that actually delivered content, and requests skip benched or usage-maxed accounts outright. Failover and retry both stop once content has reached the client. The pool also releases the upstream HTTP stream deterministically when a consumer stops mid-stream.
- The traffic log records why upstream calls fail: `response.failed`/`error` SSE events are written as `upstream_stream_error` records with the upstream error payload, and `upstream_usage` records (plus the account token tally) cover `response.incomplete` terminals, which bill real usage.

## 0.11.0

### Changed

- Multi-account balancing now compares accounts on their longest usage window (the weekly budget) instead of the payload's primary slot. The upstream usage payload is plan-dependent — some plans report only a weekly window while others keep a 5h window plus a weekly one — so the primary slot no longer identifies a horizon: comparing it across accounts mixed a weekly percentage against a 5h percentage and could route sustained traffic into a small plan's scarce weekly budget while a large plan idled. Windows are now identified by duration (`limit_window_seconds`), the balanced strategy equalizes weekly consumption as a percentage of each plan's own capacity, and short-window exhaustion remains covered by proactive benching and failover. Benching still considers every reported window.
- The per-account "more" token breakdown (desktop Accounts card, `window_tokens` on the account status payload) is now scoped to the account's longest usage window instead of the 5h bucket, so it accumulates over the weekly budget rather than clearing every few hours. The payload carries the window identity (`window_label`, `window_seconds`; `scope` is now `current_usage_window_via_this_relay`), and the panel title names the window it covers (e.g. "This weekly window, via this relay"). On upgrade, breakdowns previously anchored to a 5h bucket start fresh once; existing fields (`models`, `totals`) are unchanged.
- Account cards render only the usage windows the upstream actually reports. The synthesized idle "5h window · 0% used · starts with the next request" row is gone: plans without a 5h window no longer show a fabricated one.

### Fixed

- `pytest` from the repository root now collects only the real test suite (`testpaths`), instead of crawling into gitignored desktop runtime bundles whose vendored packages fail collection and shadow `src/airelay`.

### Added

- Structured outputs on Claude chat completions. `response_format.type=json_schema` and `json_object` on `claude:*` models now map to the claude CLI's native `--json-schema` enforcement (`json_object` enforces the permissive `{"type": "object"}` schema), instead of returning a 422. The response `content` is the enforced JSON only — the model's surrounding prose never reaches a client that asked for JSON — and on streaming requests the JSON text streams as the content deltas (the CLI's StructuredOutput fragments), with a result-envelope fallback if no fragments arrive. Enforcement runs as an internal tool turn upstream, so schema-enforced calls bill some additional output tokens. Unsupported `response_format` shapes are still rejected loudly, including on `/v1/completions`, where the parameter does not exist in the OpenAI API and silently ignoring it would hand unenforced text to a client that asked for JSON.
- `/v1/models` now publishes each model's structured-output support under `airelays.structured_output` (`parameter`, supported `types`): `json_schema` + `json_object` for Claude models, `json_schema` for OpenAI models (translated for the subscription backend, as before). The desktop Models tab and `airelays models` advertise it alongside the reasoning modes.

### Fixed

- Streaming requests no longer swallow errors (found by adversarial review). Request validation used to run inside the response generator, after the SSE headers were committed, so an invalid `reasoning_effort` or `response_format` on a `stream: true` request produced an empty `200` stream instead of an error. Claude streaming requests now validate before headers and return real 4xx status codes; both OpenAI streaming routes now contact the upstream and await its first event before committing headers, so upstream rejections surface as real status codes too. Failures that happen after streaming has started (provider timeouts, CLI failures) now emit an OpenAI-style in-band `data: {"error": ...}` event instead of silently truncating the stream — including the CLI's exit-0 error envelopes, which the streaming paths previously narrated as assistant content.
- `reasoning_effort` is now honored on `/v1/completions` for OpenAI models (it was silently dropped there while chat completions and the Claude runtime honored it), and an explicit JSON `null` effort is treated as absent on both routes instead of being forwarded as `reasoning: {"effort": null}`.
- Structured-output honesty hardening (found by adversarial review): a schema-enforced run that produces no schema-conforming output now fails loudly instead of serving prose or an upstream error message under the JSON contract; a `response_format` without a `type` is rejected like OpenAI does instead of silently degrading to unenforced text; oversized schemas (200 KB serialized cap; they travel on the local CLI's argv) and NaN/Infinity values get clean 422s instead of raw OS errors; and if a future CLI ever streamed more than one structured-output block, only the first is forwarded rather than concatenating into unparseable JSON.
- The Claude runtime documentation no longer claims structured outputs are unsupported; docs/api.md, README, troubleshooting, and the LLM-readable indexes were aligned with the verified behavior above.

## 0.9.0

### Fixed

- Text-generation requests no longer fail with `422 The verified subscription backend does not currently support max_completion_tokens` when standard SDK clients send output-token limits. `max_tokens`, `max_completion_tokens`, and `max_output_tokens` now receive the same documented compatibility adaptation as sampling parameters, on both runtimes: stripped (the subscription upstreams do not honor client-set output caps), disclosed in the `x-airelays-ignored-parameters` response header, and logged as a `compatibility_adaptation` traffic record. Responses run to the model's natural stop.

## 0.8.0

### Changed

- Overview account cards no longer overflow the window. Usage meters are now stacked — window label and detail on one line, a full-width bar underneath — so detail text of any length ("0% used · starts with the next request") has room, instead of spilling out of the old fixed 160px column and scrolling the whole page sideways. The dashboard now enforces "no horizontal page scrolling" structurally: the content pane clips horizontal overflow, wide tables scroll inside their own pane, account rows are flex (the email is the only elastic piece and it ellipsizes), and notes wrap instead of clipping.
- Provider sign-in buttons now mirror each provider's account policy, derived from the same relay payload the account rows render. OpenAI (multi-account): "Sign in" with no account, "Add account" once one is registered. Claude (single-account): the Sign in button and its method menu grey out while an account is registered, with a tooltip pointing to sign-out for switching accounts.
- The desktop tray activity indicator is now a real pulse. Served requests used to swap the icon to a single near-white frame for 300ms — an abrupt blink that was easy to miss outright and, on light menu bars, actually *lost* contrast at the moment it should stand out. The tray now plays a ~1.1s pre-rendered 16-frame animation: the bolt swells from its resting green into a saturated electric green (saturation carries the signal on light backgrounds where brightness cannot), the halo expands with it, and a ripple ring emanates outward from the bolt while the glyph eases back. The final frame converges exactly to the resting connected icon, so the hand-off back to the state icon is seamless. Re-triggers restart the animation cleanly, and the animation window is announced through an expiring deadline, so the tray's every-tick self-healing sync is preserved (the animation stays under the 1.5s status-poll tick and can never fight it).

## 0.7.0

### Added

- Reasoning modes are now first-class on both runtimes. `/v1/models` publishes each model's supported modes and default under `airelays.reasoning` (verified against the live upstreams: OpenAI models accept `none`, `low`, `medium`, `high`, `xhigh` and reject `minimal`; Claude models accept `low`, `medium`, `high`, `xhigh`, `max`). `reasoning_effort` now works on `claude:*` requests too, mapped to the local CLI's `--effort` flag with case normalization — unsupported values are rejected with the supported list, because the CLI would otherwise silently fall back to its default. OpenAI forwarding is unchanged (`reasoning_effort` / `reasoning.effort` verbatim; invalid values surface the upstream's own error). The desktop Models tab and `airelays models` advertise each model's reasoning modes alongside the id.

## 0.6.0

### Added

- Configurable extra OpenAI models: `[providers.openai] extra_models` / `AIRELAYS_OPENAI_EXTRA_MODELS` advertises model ids the upstream serves but does not list in its catalog endpoint. Verified live and shipped as defaults: `gpt-5.6-sol` and `gpt-5.6-terra`. Extras are deduplicated if the catalog catches up, only extend a successfully fetched catalog (they never mask an upstream auth error), and unlisted ids continue to pass through to the upstream regardless. The desktop Settings expose the list.
- Accounts card token breakdown: each OpenAI account row gains a "more" hover showing, for the current 5h window, the input/output tokens the relay served per model plus overall totals — the ground truth behind the usage bars. Counts cover traffic through AIRelays only (usage from other apps on the same account is not included, and the panel says so); the tally resets when the window rolls over, survives relay restarts, and is exposed as `window_tokens` on the account status payload.

### Changed

- Multi-account balancing is now capacity-aware by default (`balance = "balanced"`): each request routes to the account with the most remaining short-window quota, so consumption equalizes as a percentage of each plan's own capacity — with plans of very different sizes (e.g. Plus + Enterprise), equal request counts drained the small plan many times faster while the large one idled. Usage is probed at launch and refreshed in the background (~12 probes/hour/account), probes are TTL-cached and single-flighted to protect the upstream endpoint, and every probe also feeds proactive limit-benching. `round_robin` (strictly equal request counts) and `ordered` remain available.
- The running version is now visible everywhere the product presents itself: the desktop window title, tray tooltip, and dashboard sidebar (e.g. "AIRelays 0.6.0"), the relay landing page, and CLI report titles. Each surface reads the version from its component's single canonical source at run time — `airelay.__version__` for the relay (`pyproject.toml` derives from it) and `Cargo.toml` for the desktop app (`tauri.conf.json` inherits it) — so what is displayed can never drift from what is installed. `scripts/set_version.py` bumps every component in one command, and the release workflows enforce agreement before publishing.

## 0.5.0

### Changed

- Multi-account requests are now balanced across accounts with capacity by default (`[providers.openai] balance = "round_robin"`), so charge always spreads instead of draining the first account while others idle. `"ordered"` (first account until its limit) remains available as an opt-in, and the desktop app now writes and exposes the balancing setting (previously the desktop-rendered config could not carry it at all). Balanced selection is least-recently-selected, which stays fair when accounts drop in and out of rotation; conversation affinity is unchanged.
- Launch-time pool warm-up: a multi-account relay probes each account's usage and model catalog in the background right after startup, benching accounts that are already at their limit and enabling model-aware balancing from the very first request — a fresh process no longer relearns an exhausted account by wasting a request on a guaranteed 429. Logged as an `account_pool_warmed` traffic record.
- `POST /v1/relay/accounts/refresh` (desktop Refresh, `airelays accounts refresh`) no longer clears usage-limit holds before re-checking: releases are evidence-gated on a fresh usage report showing capacity. The previous clear-first design opened a window in which live traffic hit a known-exhausted account and earned an extra 429 (observed in production traffic logs). The refresh action now also writes an `accounts_refresh` traffic record.

### Fixed

- Account failover now covers every account-scoped failure, not just upstream HTTP errors: transport failures (DNS, connect, TLS, timeouts) are surfaced as structured 502s and routed to the next account, dead credentials (including persistent 401 after a token refresh) bench the account and fail over instead of failing the request while a healthy account sits idle.
- An account at its very last failover attempt is now benched like any other, so an exhausted final account is no longer re-selected and hammered with guaranteed 429s by subsequent requests.
- Usage-driven benching reads every reached-limit signal the upstream payload carries (`limit_reached`, `allowed`, the nullable reached-type, and per-window percentages) instead of a single undocumented field, benches for the longest exhausted window (a maxed weekly window no longer re-bench-flaps every 5 hours), and a stale usage snapshot can no longer release a bench placed after the snapshot was taken.
- Usage-limit markers in error bodies are only trusted when structured (or on a real 429), so a client error whose body merely echoes marker text can no longer bench the entire pool.
- Failover order now tries healthy accounts before benched ones; a transient-error cooldown can no longer truncate a multi-hour usage bench; benches survive transient account-storage read failures instead of being laundered by pool reloads; dropped accounts' HTTP clients are closed instead of leaked; conversation-affinity eviction no longer wipes every affinity at once; "all accounts unavailable" is only reported when it is true, with an accurate earliest-retry time.

## 0.4.0

### Added

- Claude runtime: explicit `claude:*` model ids served through the local `claude` CLI under its existing subscription sign-in. Text `/v1/chat/completions` and `/v1/completions` (stream and non-stream), stateless, loopback-only; unsupported routes, states, and parameters are rejected locally and explicitly (ADR 0004). Enabled by default; opt out with `[providers.claude].enabled = false` or `AIRELAYS_ENABLE_CLAUDE=false`. `airelays doctor` includes Claude readiness checks.
- Claude sign-in and sign-out: browser flow (`claude auth login --claudeai`), headless flow (`claude setup-token` on any browser-equipped machine, then `airelays claude set-token` — stored 0600, survives service managers and reboots), and `airelays claude logout` (removes the stored token, then runs `claude auth logout`). The desktop app offers the same flows: a sign-in split button ("In a browser (this machine)" / "With a token (any device)"), a code-entry field for the browser flow's final step, and per-row sign-out with a confirmation that explains the machine-wide effect on the `claude` CLI.
- Claude subscription usage: `GET /v1/subscription/status?provider=claude` returns the 5-hour and weekly windows (plus per-model weekly caps when reported) in the same normalized shape as OpenAI usage. The upstream usage endpoint is aggressively rate-limited, so the relay caches briefly, single-flights refreshes, serves honestly-labeled stale snapshots during lockouts, and persists the guardrail state across restarts. The desktop Accounts card renders both providers identically — usage bars, reset times, and an "At limit" badge.
- Provider identity in the model catalog: `/v1/models` Claude entries carry provider, upstream model, and route-capability metadata; `airelays models` and the desktop Models tab group model ids by provider.

### Changed

- The Claude runtime is no longer labeled experimental. The `experimental` field was removed from `/v1/models` entries and provider status payloads, Claude model `owned_by` is now `airelays-claude-subscription`, error messages say "The Claude runtime …", and UI badges and labels dropped the tag. The enable switch is now `AIRELAYS_ENABLE_CLAUDE` (the legacy `AIRELAYS_ENABLE_CLAUDE_EXPERIMENTAL` name is still honored, and desktop settings files written under the old name keep loading). The runtime's guardrails are unchanged: local-only, loopback-only, stateless, explicit rejections outside the published route subset.
- Provider routing is explicit and model-driven: `claude:*` ids select the Claude runtime when it is enabled; other ids select the OpenAI runtime. AIRelays rejects requests when the selected runtime is disabled or the route is outside that runtime's published subset.
- The relay's status route refreshes Claude CLI probes in the background with hard timeouts; status responses return immediately even when the `claude` binary is slow or hung.
- Desktop Overview: the Accounts card shows OpenAI and Claude section headers. The Claude sign-in button shows an "Off in network mode" badge while the relay is exposed to the network (the runtime is loopback-only) and offers a one-click switch to "This machine only"; a signed-in Claude that network mode paused stays visible as a "Paused" row.
- Documented upstream terms and personal use: the disclaimer (root and docs site) explains that AIRelays drives provider-owned tooling under the account holder's own sign-ins for ordinary individual use, and links the official Anthropic and OpenAI terms and policy pages to review. A new FAQ entry summarizes the same point.

### Fixed

- Claude routes no longer fail with `422 Claude experimental mode does not support temperature` when standard OpenAI SDK clients send sampling parameters. `temperature`, `top_p`, `presence_penalty`, and `frequency_penalty` now get the same documented adaptation as on the OpenAI runtime: stripped (the local `claude` CLI has no sampling controls), disclosed in the `x-airelays-ignored-parameters` response header, and logged as a `compatibility_adaptation` traffic record.
- Desktop Claude sign-in on a GUI-launched app: the extended startup PATH also locates the `claude` CLI, and on Windows the `claude` .cmd shim is invoked correctly.
- Headless Claude setup: `airelays claude set-token` stores a token that keeps working under systemd, launchd, and docker, where shell exports never reach the relay process.

## 0.3.0

### Added

- Models listing: a desktop Models tab and a CLI command (`airelays models`, `--json` supported) list every model id the running relay accepts, with one-click copy of the exact id.
- Desktop supervision: crash auto-restart with capped backoff and native notifications (Settings → Launch, default on; a deliberate Stop never respawns), "Start AIRelays at login" via the OS-native mechanism on all three platforms, and automatic relay start when the app opens (skipped when a relay already answers on the address).
- Tray activity indicator: the tray icon blinks once when new requests were served since the last poll (`requests_total` in `/v1/relay/status`).
- Sign-in flows can be cancelled from the banner; a deliberate cancel is reported as information, not a failure.
- Account balancing proactively skips accounts whose usage report already shows a reached limit, in addition to reacting to live 429s; `POST /v1/relay/accounts/refresh` (CLI: `airelays accounts refresh`) clears the holds and re-checks capacity on demand.
- Multiple-account management from the desktop: per-account sign-out buttons and an "Add account" split button offering browser or device-code sign-in per attempt.

### Changed

- Relay health is now reported truthfully and robustly. The desktop derives liveness from `/healthz` (exempt from auth and rate limits) with brief down-flip debouncing, fetches the rich status payload separately, and shows "Running — not responding" instead of "Stopped" when the relay process is alive but not answering. The dashboard, sidebar, and tray always agree.
- The relay's status route no longer runs provider probes in the request path: credential reads are briefly cached and account rediscovery is throttled. Status responses return immediately.
- Per-line stream logging (one record per upstream SSE line) is now opt-in via `[logging] stream_lines` / `AIRELAYS_LOG_STREAM_LINES` (default off). Summary records — request, tokens, status, errors — are always logged. This keeps traffic logs compact and the Traffic view complete on busy relays.
- The Overview tab was restructured: one Accounts card with per-account usage bars labeled with the real window names ("5h window", "Weekly"), a single Refresh action, quieter tertiary buttons, and amber (not red) for self-resetting quota limits. Endpoint URLs appear once, and only real, reachable addresses are listed (self-assigned 169.254.x.x interfaces are filtered out).
- Documented the compatibility layer in README ("What The Relay Changes") and docs/api.md: rejected sampling parameters are stripped and disclosed via the `x-airelays-ignored-parameters` header; `reasoning_effort` passes through verbatim, and omitting it means the upstream's low default — set it explicitly for parity with the official apps.

### Fixed

- Desktop: the app now extends its PATH with standard user bin directories at startup (GUI apps inherit a minimal PATH), so PATH-installed relays are found.
- Traffic view: real requests are no longer evicted from the view by monitoring or stream chatter; token counts (input/output) are shown per request; the reader's memory and CPU are bounded.
- Tray icon: the icon re-asserts itself on every poll, so it can no longer stick out of sync with the actual connection state.
- Sign-in flows: replacing or cancelling a sign-in cleans up completely (no orphaned flow holding the OAuth callback port), abandoned flows time out, and failure messages include the CLI's stderr.
- Supervision edge cases: concurrent starts cannot double-spawn the relay; a benign start collision no longer mislabels a healthy relay as Failed; auto-restart stands down when an external relay owns the port; Restart explains itself when the answering relay isn't app-managed.
- Multiple-account discovery derives identity from the auth record (email/plan now always populate), and a newly added account is picked up by the running relay without a restart.
- Model-aware routing for mixed-plan pools: requests route only to accounts that expose the requested model, and `/v1/models` advertises the intersection.
- Headless sign-in: `airelays login` auto-selects the device-code flow on SSH and displayless machines; device-flow errors are readable.

## 0.2.5

- Added `airelays doctor` for local setup checks, relay-token validation, OpenAI login readiness, live upstream `/models` probing, and an optional tiny `/responses` smoke test.
- Cached successful OpenAI upstream model-list responses for five minutes by default, with an explicit `models_cache_ttl_seconds` setting, auth/account-scoped invalidation, and `/v1/relay/status` cache diagnostics.
- Documented the OpenAI model-list cache controls, including `AIRELAYS_OPENAI_MODELS_CACHE_TTL_SECONDS` and `models_cache_ttl_seconds = 0` to disable caching.

## 0.2.4

- Normalized verified `/v1/responses` file-input paths so local `POST /v1/files` ids and raw Base64 `input_file.file_data` plus `filename` are accepted on the subscription-backed route.
- Rejected unsupported token-limit parameters explicitly across the OpenAI-shaped text-generation routes: `max_output_tokens` on `/v1/responses`, `max_completion_tokens` on `/v1/chat/completions`, and `max_tokens` on `/v1/completions`.
- Redacted inline `file_data` payloads from JSONL traffic logs and refreshed the user documentation to match the verified compatibility boundary.

## 0.2.3

- Removed the remaining OpenAI API-key exchange, storage, and setup hints so AIRelays stays strictly subscription-backed for upstream inference.
- Improved native `POST /v1/responses` compatibility by normalizing direct `text.format.type=json_schema` requests and accepting `conversation` as either a string id or `{ "id": "..." }`.
- Clarified the `/v1/responses` compatibility boundary across the user documentation and LLM index files.

## 0.2.2

- Reused and migrated legacy AIRelay macOS keychain sessions so existing subscription logins continue to work after upgrading to AIRelays.
- Clarified compatibility with earlier AIRelay config, data-dir, and keychain naming in the user documentation.
- Added explicit protected-mode and open-mode `curl` verification examples for listing models and sending a simple query.

## 0.2.1

- Added first-class open local relay mode through `airelays init --no-auth`, `airelays serve --no-auth`, and `AIRELAYS_REQUIRE_BEARER_AUTH=false`.
- Clarified protected and open launch modes across the CLI output, landing page, and user documentation.
- Added a MkDocs documentation site and GitHub release workflow for tagged releases, GitHub Releases, docs deployment, and PyPI trusted publishing.

## 0.2.0

- Published `AIRelays` with package name `airelays` and CLI command `airelays`.
- Added `airelays init`, `airelays status`, `airelays token show`, and `airelays token rotate` for first-run setup and local token management.
- Added a local config file at `~/.config/airelays/config.toml` with `AIRELAYS_*` overrides and legacy `OPENAI_ENDPOINT_*` fallback support.
- Added default bearer-token protection for `/v1/*` and `/no-tools/v1/*`.
- Added in-memory per-IP request rate limits, concurrent-request caps, and temporary blocks after repeated invalid tokens.
- Added protected `GET /v1/relay/status` diagnostics and reduced public `GET /healthz` to a minimal liveness payload.
- Added bounded local upload limits with explicit `413` failures instead of unbounded buffering.
- Made bearer-token bootstrap explicit by default: `airelays init` creates the token, while `airelays serve` fails fast if bearer auth is enabled and no token is configured.
- Clarified relay-token setup and client usage in the CLI output, startup banner, and user documentation.
- Corrected auth readiness so API-key-only state is not reported as request-ready.
- Moved upstream auth storage to AIRelays-owned state instead of reusing Codex-owned auth storage.
- Removed `codex_home` from the public AIRelays configuration surface.
- Added structured security events to the JSONL traffic log.
- Updated the landing page, docs, and API guidance to use the AIRelays token as the client credential.
- Added GitHub Actions workflows for CI and PyPI publishing preparation.
