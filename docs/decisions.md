# Decisions

What shaped thura and why, one entry each, newest last: a pack added, Rust
chosen for a module, a dependency taken, a schema tradeoff, an
integration. Read this before working in those areas. Record yours in the
same commit as the change: `lidza decision add "Title" --why "..."`
(MCP: `lidza_decision_add`). A recipe in docs/lidza-guide.md says how
this app does something; a decision here says why it is done that way.

## Reuse the uploaded prototype behind a preview boundary

Preserve the supplied six-app interactions while making the persistence boundary explicit. Imported JavaScript stays in `src/workspace` with ESLint enabled; `allowJs` supports an incremental TypeScript conversion. New product pages are strict TypeScript and use generated API clients. Lucide React 1.52.0 supplies the prototype's icons. The preview has its own local-storage namespace and a persistent sample-data banner.

## Invite-only account and contact foundation

Use the published Līdza auth/db packs. The developer chose invite-only workspaces, workspace-owned data, and owner/admin/member roles. Public registration and external providers are disabled; local password accounts are an explicitly provisional implementation choice. Initial account/workspace creation uses operator MCP tools. Contacts are workspace-scoped in SQL and each request checks current membership, so a session cannot retain revoked access. Invitation acceptance, membership management, and production mail will follow in later slices.

## Atomic invitations and serialized role administration

Use random 256-bit invitation tokens and persist only their SHA-256 hashes. Invitation creation and transactional mail delivery jobs commit together; new invited accounts use Līdza password validation/hashing and are inserted with membership and token consumption in one transaction. Existing accounts must authenticate as the invited subject. Workspace-row locking serializes role changes, revocation, and acceptance; last-owner checks cannot race, and acceptance never overwrites an existing role. Owners manage privileged roles; administrators manage ordinary members.

## 2026-10-08: Who owns the data: Each workspace owns its data; access is limited to its members and ex…

Why: Answered in the brief interview (docs/brief.md): Each workspace owns its data; access is limited to its members and explicit grants. Every query is scoped by it; the most expensive answer to change later.

Touches: docs/brief.md

## 2026-10-08: Pack db added

Why: Persist workspace membership and contacts in Postgres; auth uses the same database.

Touches: lidza.json, packs.go

## 2026-10-08: Pack jobs added

Why: Queue transactional invitation emails and subsequent mailbox deliveries.

Touches: lidza.json, packs.go

## 2026-10-08: Pack mail added

Why: Send invitations and account recovery using the official provider boundary.

Touches: lidza.json, packs.go

## 2026-10-08: Pack storage added

Why: Store immutable inbound MIME and private mail/Drive attachments through the official local/S3 boundary.

Touches: lidza.json, packs.go

## 2026-10-08: Mailbox-specific delivery and signed inbound relay

Why: Resolve each mailbox’s sealed credential prefix inside a custom delivery job using a non-queued official Mail instance; preserve the global invitation handler. Serialize draft/send/undo transitions and verify HMAC over raw MIME before ingestion. Keep storage private, expose capture truthfully, and sandbox sanitized email HTML. Document at-least-once transport and deployment relay requirements.

## 2026-10-08: Private versioned Drive with resumable uploads and gateway shares

Why: Use 1 MB chunks and 24-hour sessions scoped to the initiating member, with a 10 MB file limit. Verify chunk/file SHA-256, serialize finalization, preserve immutable versions and reject stale replacements. Share tokens are random and hashed; downloads recheck expiry, revocation and trash through the app, optionally matching an authenticated recipient. No public object URLs or executable previews are issued.

## 2026-10-08: Optional ONLYOFFICE connector with signed and versioned saves

Why: Pin DocumentServer 9.0.4 for integration tests and expose DOCX/XLSX editing as a separately configured service. Sign editor configs and short-lived immutable source tickets, check current workspace membership at source/callback access, constrain saved-file downloads to the configured origin without redirects, and serialize callback saves with optimistic version checks and checksum-based idempotency. Community edition is AGPL-3.0; no fidelity or production-readiness claim follows from the connector alone.

## 2026-10-08: Bounded timezone-aware calendars and ICS interoperability

Why: Use compatible FullCalendar 6.1.21 standard plugins with Luxon, loaded on demand. Keep all-day dates separate from instants, retain IANA recurrence zones, bound rules/views, skip nonexistent DST occurrences before COUNT, and select first ambiguous occurrences. Use row-locked sequences and explicit exception resets. Import ICS atomically by calendar-scoped UID/sequence, preserving cancellation and Unicode; export VTIMEZONE. Permit only the empty stylesheet's CSP hash for the widget's CSSOM rules, without enabling arbitrary inline styles.

## Calendar RSVP grants and transactional reminders

Event invitations use official mail-pack transactions and a per-version dispatch
ledger. RSVP grants bind an attendee to one event sequence, hash random 256-bit
tokens, expire after 30 days, and convey no workspace membership. ICS replies
must carry the grant and match UID, sequence, and attendee; ordinary incoming
email headers never authorize replies. Responses currently apply to a series.
Personal reminders use minute schedules, current membership checks, bounded
recurrence expansion, and a transactional notice ledger so retries cannot queue
duplicate notices. A fifteen-minute catch-up window bounds late delivery.

## Matrix through the current-membership API boundary

Use an outbound-only Matrix application service and virtual account identities.
Thura's Go API holds the application-service token and checks current workspace
and private-room grants on every operation; no Matrix credential is issued to
the browser. This initial protocol client replaces the research's browser SDK
recommendation because direct Matrix tokens would require a separate revocation
and device lifecycle. Rooms are explicitly server-readable. Federation grants
apply to a shared channel, with admin-controlled invitations/bans and joined
history. A dedicated two-domain Synapse v1.139.0 test proves bidirectional
messages, authorized file bytes, transaction-id deduplication, and remote bans.
Encrypted-room/device recovery work remains a separate design decision.

## Scoped LiveKit access and explicit media lifecycle

Meetings map workspace-owned UUIDs to server-controlled LiveKit room names.
The control plane uses the official protocol package for scoped JWTs and signed
webhooks, with no new authentication authority. Guests, recording and
transcription are disabled in the first version. Cameras/microphones start off.
Short token lifetimes bound admission reuse; webhook checks and a minute
reconciliation job terminate revoked participants. Self-hosted token reuse and
in-flight webhook delivery create a documented revocation window, so media
revocation is not described as instantaneous. Ended rooms cannot be recreated
when the required SFU auto-create setting is disabled. Physical-device and
restrictive-network acceptance remain deployment gates.

## 2026-10-08: Dependency github.com/livekit/protocol

Why: Use the official LiveKit token grants and signed webhook verifier rather than hand-built JWT or checksum verification. The vendor client confines the room-service protocol to workspace-bound meetings.

## 2026-10-08: Dependency github.com/teambition/rrule-go

Why: Use a maintained MIT recurrence parser rather than inventing RRULE parsing. The Calendar wrapper bounds occurrence count and time range and tests timezone/DST semantics.

## Drive budgets and reference-aware recovery

Serialize workspace quota reservations and immutable version saves with the workspace lock. Count all retained versions and active upload reservations; bound files, folders, sessions and versions so API listings cannot silently hide newly created resources. Purge requires an administrator and an already trashed file. Queue object deletions in the metadata transaction and recheck references in workers. A 48-hour orphan grace period protects in-flight writes, with prefix subdivision to avoid first-page starvation. Offline recovery bundles keep a checksummed Postgres dump and local object inventory together, refusing populated restore targets. Provider state and secrets require separate operator backup sets.

## Deferred page code and private page metadata

Use TanStack lazy route components so the router resolves page code before server rendering and hydration. Separate sign-in from the authenticated workspace shell and load each application tab on demand. Keep shell CSS in the entry to avoid an unstyled hydration frame. Prerendered routes preload only their own module and static dependencies, avoiding a hydration loading waterfall; dynamic tab imports remain deferred and static pages retain zero scripts/preloads. File downloads use a small shared helper instead of importing the Mail renderer. Rolldown media groups capture package modules without recursively capturing shared React dependencies; strict execution order preserves initialization across chunks. A browser network test proves unopened applications and LiveKit remain unloaded. A shared static route metadata file drives server heads and browser navigation, with generic descriptions and noindex for private/account/share/invitation pages; it never includes workspace data or URL tokens.

## Debian Postfix as the default deployment mail transport

The developer selected the mail transport available through Debian/Linux packages and explicitly left hosts and domains to deploying users. Use Debian Postfix with the official Līdza SMTP provider, a persistent MTA queue, and exact recipient mappings into Thura's existing signed raw-MIME ingestion. The pipe adapter returns a temporary failure until Thura acknowledges persistence; repeated raw deliveries retain a stable idempotency key. Hostname, mailbox mappings, inbound secrets and app origin are operator settings. No fixed public host/domain or new public-registration policy is inferred.

## Serialized draft autosave

Persist edits after a 750 ms pause with one write in flight per editor. Drain newer snapshots before queueing a send, retain dirty state after failures, and show save status explicitly. A reload/close warns while edits remain unsaved; internal unmount attempts a final flush. Closing a browser before acknowledgment can still lose edits. Cross-browser concurrent editing remains last-write-wins; this is not a collaborative editor.

## Bounded complete Mail and Contacts lists

Replace the latest-200/first-500 API truncation with ordered cursor pages and literal server-side search. Fetch one extra row to prove whether another page exists; validate limits/search/cursor size and enforce membership before reading or parsing a cursor. Use timestamp/ID and name/ID pairs to handle tied sort values without offsets. Cursors select positions, not permissions, and concurrent edits can reorder a live listing; the client deduplicates IDs while rendering. No snapshot-consistency guarantee is implied.


## Mail contact suggestions and attachment-preserving forwards

Recipient fields query the existing workspace-scoped Contacts API after a short pause, returning at most ten matches. Explicit keyboard-focusable buttons insert only the address into the unfinished last comma-separated recipient. Manual entry remains available when the directory is unavailable. No Contacts page module or new dependency is loaded.

Creating a forward locks its source message, checks that it belongs to the authorized target mailbox, and copies attachment metadata in the draft transaction. New attachment IDs reference the same immutable private objects, preserving bytes without a second storage write. Replies do not copy attachments. The existing ten-file/10 MiB combined limit applies to forwards; rejection rolls back draft creation. Any future Mail purge must check all attachment object references before deleting source objects. `forwardId` is a create-only field and is rejected on draft updates.

## 2026-10-08: Mailbox threading and cross-app handoffs

Why: Use mailbox-scoped RFC message headers and bounded cursor pages for conversations; normalize reply recipients server-side and keep forwarded objects immutable. Calendar meeting references preserve physical locations and use event sequence checks. Cross-app intents require explicit user actions; browser storage holds only app/theme preferences. SMIP chat and file transport is a separate protocol track, as specified by the developer.

## 2026-10-08: Importable application factory on Līdza v0.1.89

Why: The framework update requires a clean root and integration tests in tests/. Application wiring and shared page metadata now live in app/, with app.New accepting the frontend filesystem. main embeds the production frontend; integration tests construct the same application without embedding frontend files. Existing tests and assertions are preserved.

## 2026-10-08: Read current drafts and scope browser upload recovery

Why: Navigation snapshots never initialize an editable draft until a fresh authorized server read succeeds. Upload recovery fingerprints bind account, workspace, destination, filename, content type and bytes without storing plaintext metadata. Removed sessions permit an explicit restart; restricted browser storage does not block ordinary uploads.

## 2026-10-08: SMIP/0.1 chat and file transport reference

Why: Implement the developer-specified two-server chat/file protocol in isolated internal/smip and docs/protocols files while app completion proceeds separately. Use standard Ed25519 and TLS 1.3, explicitly paired keys/recipient policies, fixed canonical signing bytes, atomic durable receipts and immutable retry IDs. The Unix reference journal deliberately uses a private single-writer persistent filesystem for atomic rename/fsync tests; eventual Thura adapters must use database/storage packs. The first reference is server-readable and not mounted in Thura; payload encryption, public discovery and application adapters need separate versioned work. Map Matrix, SMTP, calendar, file and media boundaries rather than silently weakening their semantics.

## 2026-10-08: Pack audit added

Why: Complete roadmap milestone 1 with durable transactional workspace access and sharing audit events and operator audit visibility using the official pack.

Touches: lidza.json, packs.go

## 2026-10-08: Complete private previews and the isolated email reader

Why: Use standard-library bounded image decoders and the official storage/jobs packs. Cache one private version-bound Drive preview per file, re-encode first-frame PNG/JPEG/GIF thumbnails, and escape bounded UTF-8 text. Mail retains raw/source MIME while one server formatting allowlist, DOMPurify and sandbox/CSP protect reading; opt-in authorized CID thumbnails never enable remote content. PDF and active-document previews remain unsupported.

## 2026-10-08: Retain Matrix history across polling and reconnect

Why: Keep displayed windows by event ID, anchor backward paging to the first window and bridge reconnect gaps through at most 20 provider pages per refresh. Expose remaining gaps for explicit continuation, preserve history through transient failures and hide it on authorization errors. SMIP remains a separate first-release-excluded track.
## 2026-10-08: SMIP durable sender outbox and uncertain outcomes

Why: Persist the immutable signed packet and attempt marker before HTTP, and record acceptance only after a verified receipt is durably committed. Lost responses and interrupted attempts remain uncertain and retry the original packet, including after expiry for receipt reconciliation. Permanent errors pause for explicit operator resume; an expired packet is definitely unsent only when no attempt was recorded. Share the private Unix reference journal with bounded retention and due pages, retain historical public keys, and leave transactional Thura jobs/storage adapters as a separate integration.

## 2026-10-08: SMIP workspace consent and explicit immutable file import

Why: Freeze operator-paired server keys separately from transactional owner/admin bindings. Persist verified packets and receipts in Postgres before acknowledgement, never grant membership from a signature, and bound retained inbox records/bytes. Review only text and metadata; require a current member to explicitly import signed file bytes through Drive quota, immutable storage and audit transactions. Keep a dedicated API-hosted wire endpoint and explicit client profile, direct TLS 1.3, default-disabled capability and unchanged Matrix conversations.

## 2026-10-08: SMIP app outbox, durable dispatch and immutable Drive snapshots

Why: Commit signed packets and jobs together, recheck membership and consent under the workspace lock before authorizing each attempt, persist uncertainty before HTTP, and record acceptance only with a verified durable receipt. Freeze explicit peer origins and historical key trust; use unique attempt tokens, bounded reconciliation/backoff and an attempt budget. File sends retain verified immutable snapshots after source edits/trash. The browser retries lost queue responses with the same transaction ID and distinguishes queueing from transport acceptance, reading and import.

## 2026-10-08: Cancel SMIP sends only before a durable attempt

Why: Owners/admins need to withdraw an individual queued copy without disabling its whole stream. Share workspace/row locks with dispatch, require zero attempts, retain the original packet and quota, audit atomically, and make retries terminal and idempotent. Attempted packets cannot be recalled and the wire protocol stays unchanged.

## 2026-10-08: Admin page Server setup

Why: The server administrator manages encrypted draft/published snapshots, operator-paired providers and global policy in the existing admin frame. A one-time operator token creates the first account atomically; existing deployments require explicit ADMIN_USERS, and workspace roles grant no server authority. Optimistic revisions prevent stale tabs; publication, initial workspace/mailbox and audit commit together. Restart all nodes activates one snapshot, never individual draft fields. Refuse storage relocation while app objects exist. No secret is rendered, logged, returned or stored in browser persistence.

## 2026-10-08: Redirect unfinished installations into server setup

Why: Without accounts only /setup is reachable as a page. Until configuration is published, signed-in operators automatically enter the official /admin/setup wizard and other visitors sign in on /setup. An application-wide gate blocks normal APIs with 503, preserves setup assets and health, rechecks shared database state on every request, and leaves previously published settings available during draft restarts.

## 2026-10-09: Upgrade Thura to published Līdza v0.1.90

Why: Use the newest published framework and CLI through lidza update. Keep Thura operator-token bootstrap and explicit server-administrator authorization; the framework owner-claim model is additive and does not replace this flow. Regenerated schema includes the non-destructive owner-claim migration, and Docker pins the same release. Preserve app-specific ignore rules while excluding the new owner-claim token directory from Git and Docker contexts.

## 2026-10-09: Gate first production traffic on successful node activation

Why: Publication alone cannot prove that a process has loaded its mail, storage and policy settings. Register the activated revision only after decrypting, validating and successfully reconfiguring the official packs; first installations remain restricted and /readyz returns 503 until then. Existing initialized nodes retain availability through their previous valid settings during rolling updates. Explicit externally configured test fixtures are recognized only in test mode, and cannot initialize production without an encrypted snapshot.

## Check saved providers before publishing setup

Email and storage checks use separate official-pack instances filled only from the encrypted draft, avoiding mutation of live providers. Explicit administrator confirmation permits one test email to that administrator and one unique storage object. Durable intent/audit precede network contact; repeated IDs never repeat side effects. A master-key HMAC binds success to relevant provider settings, and a newer intent supersedes earlier success. Publish requires matching successful checks. Generic result states avoid provider error leaks, and failed storage cleanup identifies only the reserved unique object for manual removal.

Storage location freezes after first publication, even before app content exists. Checking for existing files alone cannot prevent old nodes or concurrent uploads writing to the prior backend during a configuration change. Changing credentials for the same location remains supported; relocation needs a coordinated offline migration.

## 2026-10-09: Patch Go and affected transport dependencies

Why: Go 1.27.2 and fixed x/net, DTLS, STUN, CEL and gRPC releases remove reachable/imported security advisories. Staticcheck 2026.2.1 needs published x/tools v0.51.0 to read the patched compiler export format; scripts/install-analysis-tools.sh builds that analyzer in an isolated module for cloud setup and CI without changing application dependencies.

## 2026-10-17: Person-first Correspondence mail slice

Why: Reuse explicitly saved contacts as the manual organization funnel and their optional company field for a secondary rollup. Parse exact mailbox identities after a bounded SQL candidate scan; retain workspace authorization, cursor pagination, and original-message handoffs. This first slice covers mail only; normalized organizations, historical affiliations, qualification suggestions, chat, calendar and document links remain follow-up work.

## 2026-10-17: Preserve native light-dark theme colors in production CSS

Why: Thura changes color-scheme at runtime. The default CSS target lowered light-dark() to static compiler helper variables, leaving invalid concatenated colors when neither helper was defined. Preserve native CSS with cssTarget: esnext so the existing shared palette works for both themes. Correspondence reuses the workspace tokens and secondary controls; its browser test checks actual light and dark background colors.

## 2026-10-17: Correspondence source records and explicit associations

Why: Matrix owns chat messages, while Thura owns conversation, Drive, meeting, and calendar metadata. A unified source-record query supports existing exact mail matching, named file recipients, local participants, and calendar invitees without inventing message or attendance history. Explicit contact/source links cover external relationships and unrelated project documents; every read rechecks source permissions. A tuple cursor includes source to distinguish equal timestamps/IDs across tables. Single-record metadata endpoints let existing apps open older items beyond their recent-list limits. The person remains primary and organization remains an optional current-contact rollup. Source content indexing and automatic suggestions are separate work.

## 2026-10-17: Live person-scoped content search

Search Matrix using the current virtual user's native room-filtered search endpoint, never the application-service bot or a shared message index. Do not join rooms during search. Use live current-version Drive text extraction with checksums, bounded ZIP/XML parsing, and an optional timed Poppler PDF process. This avoids retaining stale private text after edits, replacement, or access changes. Keep one timeline entry per source, with excerpts and Chat search handoff; cap candidate scanning and surface partial coverage. Matrix endpoint contract: https://spec.matrix.org/v1.16/client-server-api/#searching.

## 2026-10-17 — Zero-based communication workspace

The user selected Mail-0/Zero as the visual foundation and explicitly rejected admin dashboard templates. Adapt Zero's neutral light/dark palette, compact navigation, separated list/reading panels, and mobile detail/back flow to the existing React application. The source reference is commit 64c5480c341750578da0746f2db9ad84da686334; its MIT notice is retained in docs/licenses/zero-MIT.txt. The application-specific stylesheet is scoped to the live workspace. Thura keeps its own backend, authentication, source permissions, and person-first Correspondence model; no Zero AI services, provider integrations, or account system are imported.

## 2026-10-17 — Loop product name

The user selected Loop as the short, brandable feature name. Navigation, headings, contact actions, search labels, and current documentation use Loop. The feature route is /app/loop, and contact APIs use /contacts/{id}/loop with matching generated client operation names. Documentation lives at docs/loop.md. Internal database identifiers remain unchanged.

## 2026-10-17: Mobile communication flows and private default calendars

Mobile screens prioritize reading and the primary action. The live shell uses a persistent seven-app bottom navigation and an account menu, with 44px touch targets and safe-area padding. Mail uses a folder selector and a separate reader; tablet mail also switches between list and reader instead of squeezing three panels together. Secondary forms and tools use a shared compact disclosure, retaining their desktop presentation. Calendar follows viewport changes, opens in agenda view on phones, and gives the event editor its own reading space. Loop keeps person context and content search visible while moving timeline management out of the main flow. Sign-in and loading use the same workspace surfaces and theme.

Every member receives a stable private `My calendar` within each workspace on their first calendar-list request, including existing accounts. A deterministic workspace/subject UUID and a workspace-locked transaction prevent duplicates and recheck membership before provisioning. The list returns its default ID explicitly and places it first; the frontend selects it unless a source handoff or user selection requests another calendar. Existing owner-only calendar access remains authoritative. Shared calendar creation stays explicit and unchanged. Integration coverage checks stable concurrent reads and isolation between members.

Calendar creation also seeds the detail cache with the server response before selecting the new calendar, so imports and event actions cannot race a stale previous calendar during the handoff. Browser fixtures retain their assertions while following the new mobile account menu and neutral canvas colors. New viewport tests cover all seven live apps and exercise touch targets, disclosures, default calendar selection, composing, and returning to the inbox at 320–1440px.

## 2026-10-17: Content-first Drive and contextual forms

Drive starts with searchable, sortable files in a saved list/grid view, compact folder navigation, and a New menu. Familiar Google Drive interaction patterns inform the organization; no Google code or assets are copied. File tools stay with the selected file; management and sharing expand on demand. Contacts starts with contacts and search, with creation/editing in an accessible native dialog. Mail labels and signature settings also use dialogs rather than permanently expanding the navigation column. Native dialogs provide focus containment and Escape dismissal. Existing APIs and permissions remain authoritative.

## 2026-10-18 — One live workspace with content-first navigation

The browser-local `/workspace` prototype is retired and redirects to `/app`; its sample app code and sign-in links are removed. Each live app now has a stable `/app/{mail,contacts,loop,drive,calendar,chat,meet}` URL so reloads, direct links and browser history select the same application. The shared app bar replaces the global side navigation, leaving each application's own controls in its local sidebar.

Header search is contextual for Mail (current folder), Contacts, Drive (file names), and Loop (person lookup or the selected person’s content). The other apps offer a workspace-scoped people/file lookup using the existing authorized endpoints. Secondary expandable tools now use the shared native dialog, including keyboard dismissal and focus containment. Mail, Contacts and Calendar use compact content views and dedicated editing actions; Drive no longer repeats a hero, search field and root headings before the file list. Desktop and phone screens are reviewed in the running app as well as through browser regression tests. Sites' local-only workflow was consulted; Thura remains the existing Go/React application and is not published as a separate Site.

The Drive view preference validator is module-scoped to prevent repeated hydration effects from fighting list/grid updates. Browser coverage observes the selected view while a file's detail pane is open. The obsolete prototype tests are replaced with live routing, search, dialog and responsive coverage with the user's explicit approval.

The shared inner-page dimensions use a 200px desktop navigation rail, 24px column gap, 16px page padding, consistent page surfaces, and compact title/action placement. On phones, local controls collapse into compact selectors and contextual actions. Dialog forms use their own grid so toolbar flex sizes cannot create oversized form gaps. Visual review covers all seven live apps at 1440×900 and 390×844, plus existing automated coverage from 320–1440px.

Settings now live at `/app/settings`, `/app/settings/mail` and `/app/settings/calendar`: appearance, mailbox signatures and label management, timezone and calendar creation. Mailbox and mobile folder switching are in the account menu; a single mailbox does not add a redundant chooser to Inbox. Loop uses the same plain page-title treatment as the other apps.

Shared controls replace system-facing selects, date/time inputs, file-input chrome and JavaScript alert/confirm interfaces. Custom combobox/listbox menus support keyboard navigation and custom date/time calendars use the shared dialog. File uploads retain the required hidden browser file input behind a Thura button. Confirmation dialogs preserve explicit destructive-action consent. Accessibility lint recognizes the shared control components; browser tests exercise the visible controls and their selections instead of hidden native options.

All seven app landing views use `AppPageHeader` and `NewAction`: a plain 20px title with one 100×44px Plus/New button in the same position. The accessible label identifies the action (New message/contact/chat/event/meeting). Editing and detail views keep their focused back navigation. Main navigation order is Inbox, Calendar, Contacts, Loop, Drive, Chat, Meet. Regression coverage compares header geometry, typography and action contents across phone and desktop sizes.

The route audit also found the legacy standalone Contacts/Members and guest/account/setup pages. `/contacts` now redirects to `/app/contacts`; `/members` redirects to `/app/settings/members`. Membership management reuses the existing permissions and APIs inside Settings, with compact member rows and an invitation dialog. Public/account/setup/share/RSVP pages use one branded `PublicLayout` with the workspace palette, forms and controls; the old utility navigation is removed. Framework-owned `/admin` screens remain in the official Go admin frame.

- 2026-10-18: The official administration frame uses an app-owned neutral Thura theme. Server setup reuses compact forms and step navigation, custom provider menus, and a dialog for draft restart. The controls asset uses the official admin Page Downloads gate; configuration actions, sealed credentials, revision checks and typed publication confirmations are unchanged. Focused workspace screens share DetailBack; phone file details hide the landing toolbar and put version history in a dialog.

- 2026-10-18: DateTimeControl composes separate reusable DateControl and TimeControl fields; the date picker contains only dates and AM/PM time selection is directly available beside the date. Calendar event editing, scheduled mail and date-range filters use the same primitives. App-local sidebars and compact behavior share a 1000px breakpoint, including the compact-screen React subscription, so medium-width Mail no longer retains an isolated desktop sidebar.
- 2026-10-18: AppSidebar is the shared sidebar implementation for Inbox, Calendar, Contacts, Loop, Drive, Chat, Meet and Settings. Small screens expose every local menu through the same visible Browse action and dialog; choosing a navigation item closes it. Loop's unselected people list remains primary content. Drive storage lives with its local menu, and preview uses one show/hide action with separate retry spacing.

- 2026-10-18: Chat uses a searchable conversation list, compact sender rows with day separators, a separately scrolling history and a persistent composer. Enter sends; Shift+Enter adds a line. Paging preserves the user's scroll position, and reconnect/access-revocation logic remains authoritative. The server resolves display names only from current workspace membership; unknown Matrix identities remain visible with the full provider ID retained in accessible descriptions and search results. Meet uses available/past meeting navigation, validated workspace links and a muted pre-join lobby. Joining still uses the existing member-scoped LiveKit API with camera and microphone initially off; no simulated call or device permission request is introduced. Both apps retain AppPageHeader, AppSidebar and shared dialogs across desktop and mobile.

## Event-scoped guest meetings and explicit transactional delivery

The user authorized invited external guests with a meeting link and PIN. Keep
ordinary member meeting links unchanged. A calendar-owned grant binds one event
to one room, with a random numeric ID/PIN, PIN hashing and master-key sealing,
fragment-based invitation URLs, rate-limited POST admission, short room-only
LiveKit tokens and existing signed webhook/minute reconciliation enforcement.
Create event/room/grant and optional invitation outbox together, so failures
cannot leave partial calendar records or send incomplete invites. Camera and
microphone start off for members and guests. Compose the shared in-call view
from LiveKit's public components to retain labelled controls at phone sizes.

## Workspace labels shared across resources

A label is workspace-owned and reusable on mail, Drive files, contacts, calendar events, chat rooms and meetings. One shared dialog offers New label first and creates plus assigns it atomically. The catalog and assignment writers serialize on the workspace lock, reuse case-insensitive names on create-and-apply retries, and preserve current workspace membership and resource-specific access checks. Settings → Labels manages the catalog; sharing a label never grants access to its resources.

Keep the existing mail_label and mail_tag table names and old label IDs so stored assignments and mailbox API clients remain compatible. New catalog entries carry workspace_id and no mailbox_id. Existing entries resolve their workspace through their original mailbox, preserving stored data without destructive migration. ResourceLabel records non-mail assignments; mail retains its existing tags and filtering queries. Resource reads always pass through the ordinary access checks, including personal calendars and direct chats.

## 2026-10-19: Shared action rows and human calendar repeat controls

Why: All application action groups use ActionRow for consistent sizing, alignment, compact icon labels and app-styled hints. Repeat choices use shared menus and date controls while retaining RRULE only at the API boundary; imported custom schedules stay unchanged until explicitly replaced. Action modals close on confirmed success and preserve failed submissions.

## 2026-10-19: Shared recipient and action controls

Why: Email and contact fields reuse RecipientInput for workspace-scoped suggestions, keyboard selection and removable recipient pills. Authentication omits directory lookup. ActionButton owns visual variants while ActionRow owns responsive placement. Dialog menus remain within the dialog scroll area.

## 2026-10-18: Shared rich text editing

Use Tiptap/ProseMirror for a shared WYSIWYG surface rather than browser editing commands. Email and calendar descriptions use a compact toolbar; native Drive HTML documents expose headings, font size, alignment, highlighting and tables. Keep plain-text email/ICS bodies alongside sanitized authored HTML. Inbound email retains its stricter reader policy. Native documents keep an account-scoped recovery copy in this browser tab and reuse Drive's authenticated downloads and resumable, version-checked uploads; DOCX/XLSX continue through the existing ONLYOFFICE integration so their formats are not silently converted. Recipient labels are inline in compose and Cc/Bcc expand into separate rows using the shared RecipientInput.

## 2026-10-19: Pack llm added

Why: Shared user-invoked AI drafting, rewriting, summaries and preparation across workspace resources, using the official LLM pack and operator-managed settings.

Touches: lidza.json, packs.go

## 2026-10-18: User-invoked AI assistance across workspace resources

Use the official Līdza LLM pack for Ollama, OpenAI, Anthropic and Google Gemini, preserving one provider interface, encrypted credential storage and token usage reporting. Keep model IDs configurable instead of a hardcoded model catalog. The server administrator configures and enables the service in Settings; it starts disabled and production fake responses are unavailable. Workspace members explicitly review the text included in each bounded request. The model receives no retrieval or mutation tools and cannot send mail/chat, modify contacts, invite participants or record calls. Outputs require a user action to insert/replace text; Drive appends suggestions so existing formatted content survives. Meet prepares agendas from supplied context and never pretends to summarize unrecorded audio. Existing resource authorization supplies the visible context; the generation endpoint accepts user-provided text and never reads other resource rows.

## 2026-10-19: Contextual AI sidebar and embedded writing assistance

Follow Gmail's interaction pattern within Thura's shared visual system: a nonmodal workspace sidebar for reading and resource work, and an embedded Help me write surface inside email compose. The sidebar shares quick prompts, a prompt box, reviewed source text, safe text output and explicit insertion with the writing helper. At desktop widths it sits beside the resource; smaller screens use a full-width assistant view below navigation and return to the resource on close. The sidebar stays open across app switches and automatically replaces its context when the viewed resource or text changes, aborting the previous request and clearing its suggestions. Closing an editor removes its insertion callback. Workspace changes clear the assistant; inline writing suggestions retain an explicit refresh guard when the draft changes. User-triggered suggested email replies create drafts and never send. Follow-ups include only the last visible suggestion within the existing bounded request, with no provider-layer changes or new model tools.


## 2026-10-19: Persistent AI context and Līdza v0.1.123

Sidebar visibility belongs to the workspace rather than an app component. App transitions mask the previous resource immediately, then select the highest-priority context offered by the current app. Viewed email IDs, file details/previews/editors and chat room IDs supply current context; changing it remounts the request surface and aborts obsolete requests. Closing a temporary contact action menu retains its reviewed contact text but removes its insertion callback. Inline writing still protects a newer draft from older output. No app switch triggers a model request.

Updated the CLI and framework module from v0.1.90 to the newest published v0.1.123 release, regenerated pack schemas/clients/recipes and applied the additive auth/job migration. Thura keeps its existing account, workspace, provider configuration and explicit AI request flows.


## 2026-10-19: Workspace-shared AI result cache

Use Postgres for durable exact-request response caching without adding infrastructure. The SHA-256 key includes the reviewed source text, file ID/version where available (including changes beyond the reviewed excerpt), user instructions/follow-up, action/system prompt, resolved provider/model, provider configuration (including credential rotation) and framework version. Only the digest and successful complete response are stored, scoped to the current workspace; inputs and credentials are not persisted as cache metadata. This lets every authorized member reuse a file summary while content or settings changes select a fresh entry. No resource-ID lookup or access grant is added: requests still require membership and explicitly supplied text. Recheck membership after waiting and generation, and check enabled state before cache access.

An atomic expiring Postgres lease coalesces concurrent equal requests across users and processes without holding database connections during model calls. Cancelled or failed requests release their lease; crashed processes expire after 45 seconds. Errors, cancelled requests, empty replies and token-limited replies are not cached. Expired entries regenerate after 30 days; successful writes prune expired entries and retain at most 1,000 entries per workspace. The assistant marks reused responses; connection tests always reach the provider.


Līdza v0.1.123 pins local storage with an `os.Root` handle. Thura records the configured directory identity at startup and checks it before app-owned object writes, retaining the existing rollback-and-retry behavior if that directory is moved, replaced or unavailable. All writes still use the official storage pack; setup probes use their separate draft-configured client.


## 2026-10-19: Drive layout follows available content width

The AI dock and file details can narrow Drive independently of the browser viewport. Container queries now hide secondary file columns when the list is narrow and use a focused detail view with Back to files when two readable panes no longer fit. Filenames remain single-line with ellipsis and full accessible names; label badges keep horizontal text and dark lettering on their pale background. Regression tests measure text width, badge height, pane boundaries and stable geometry through polling at desktop and mobile sizes. Visual acceptance requires inspecting actual names and labels, not merely checking that the page has no horizontal overflow.

The local demonstration uses loopback-only Ollama with gemma3:4b, configured through the existing encrypted AI settings and official LLM pack. A live verification generated a summary for one member, reused it for another member with no provider call, then uploaded version 2 of that same file and verified a fresh provider call and changed response. Local model data and startup configuration stay outside git.

## 2026-10-19: Embedded Office editing and explicit PDF reconstruction

The user accepts a self-hosted editor embedded in Drive. Extend the existing ONLYOFFICE integration to native DOCX/XLSX/PPTX/PDF editing and read-only imports for legacy/common document, spreadsheet and presentation formats. Convert imports into separate editable copies; never save modern bytes under a legacy extension. Keep signed source sessions, member revocation, fixed service download origins and version-conflict protection. Browser assets and sockets use an authenticated same-origin API proxy, with no application credentials forwarded to the service. Only the editor subtree permits same-origin framing. Signed callback cache paths map to the fixed upstream, not the supplied callback host.

PDF conversion uses the same self-hosted service. Scanned PDFs use explicitly requested bounded local recognition in the existing preview worker, followed by optional reviewed-text reconstruction through the official LLM pack. Līdza v0.1.123 exposes text messages, not image attachments; do not claim vision inference. The reviewed text becomes a genuine editable DOCX through a bounded OOXML writer, with the original PDF unchanged. Refuse truncated AI output. Temporary renderer files are worker scratch only; durable results remain in private storage. Runtime service installation and secrets are local demo infrastructure, excluded from git. See docs/drive-documents.md for formats, boundaries and deployment requirements.

## 2026-10-19: Full-screen file opening and shared resource menus

Why: Double-click and Enter open desktop files in a dedicated layout with an X back to Drive. Keep mobile/coarse-pointer opening read-only with the installed Community edition; the user permits ONLYOFFICE’s slim mobile editor when the installed edition supports it. Hide and inert the browse frame, relocate the existing AI dock into the document layout, and preserve HTML draft recovery and versioned saves. Reuse one bounded keyboard-accessible resource menu for file and email commands; keep conversion under Manage file so the existing five-action alignment contract remains intact.


## 2026-10-19: Free Collabora editor with mobile saves and discovered formats

Why: Thura is an open-source platform that others may host commercially; the user requires a freely deployable editor with mobile editing. Real desktop DOCX/XLSX edits were saved and reopened. The user's physical Android changes were verified in stored versions: Word version 4 and Excel version 3, B3=7, formula =B3*C3, calculated result 70. Collabora CODE is the sole service; the user explicitly requested complete removal of the previous connector. The demo pins official ARM64 CODE 26.04.5.1.

Use discovered extension/MIME edit/view actions across Writer, Calc, Impress and Draw. Writable native formats retain their format; read-only imports require a separate converted copy. PDF uses Collabora's advertised view_comment action with a read-only grant. Direct PDF-to-DOCX failed the demo fixture, so retain the explicit reviewed-recognition/Word-copy workflow. HTML and images retain Thura's native surfaces. All document conversion uses Collabora.

WOPI grants bind file/member/audience/expiry/read-only state, with current permission checks on every read/write. Row locks and persistent document locks protect immutable versioned saves, quota and duplicate checks, and block conflicting uploads. Browser assets/sockets use the authenticated same-origin proxy with no forwarded app credentials. Keep the service root, WOPI allowlist and trusted TLS deployment configuration in docs/collabora.md; secrets remain encrypted or local ignored infrastructure.


## 2026-10-19: Remove the previous editor completely

The user explicitly requests Collabora as the replacement with no alternate editor retained. Remove prior provider code, callback/source/proxy routes, browser SDK, provider selection and credentials, deprecated session bookkeeping and demo container. Replace protocol-specific tests with equivalent Collabora WOPI/iframe/conversion checks, as explicitly approved by the user. Retain original files and immutable versions. One Compose stack may deploy the app and Collabora as separate containers; do not place the office engine in Thura's minimal application image.

## 2026-10-19: Managed Postfix Compose with independent receiving and sending

Why: The user requests an included Postfix service configured by the initial wizard, including Postfix receiving with Mailgun or any other supported outgoing transport. A private token-authenticated loopback sidecar protocol publishes activated exact mailbox mappings without exposing outgoing keys or a Docker socket. First setup uses only private outbound submission until mailbox publication and activation; Postfix retains its durable queue and reloads mapping changes. Keep external signed relays and all official mail-pack providers available independently.

## 2026-10-19: Domain-discovered SMIP mail with immutable transport selection

Why: The user requires verified SMIP before the configured API provider, without silent downgrades or duplicate sends, and actual two-server delivery. A separate SMIP/0.2 profile preserves paired SMIP/0.1 chat/files. Fixed DNS/HTTPS capability discovery authenticates domain keys through TLS 1.3 and a signed short-lived document; sticky verified-domain history and required-domain policy prevent learned/explicit secure routes from falling back. Thura freezes message/provider configuration and recipient routes, commits attempt markers before network contact, and atomically stores inbound email plus its signed receipt. Retry exact secure packets; hold ambiguous API results because the official mail pack has no universal idempotency/envelope contract. Keep API recipients separate from secure recipients and expose per-recipient delivery states. No vendor SDK. The current adapter covers Mail; framework/system notification queues remain explicit separate boundaries. See docs/smip-mail.md for first-contact DNS and mixed-route header limitations.

## 2026-10-19: Admin page SMIP email domains

Why: Server administrators need to inspect learned secure delivery requirements. The official admin frame and existing server-administrator gate expose only domain registry rows for the active local mail identity across workspaces: domain, state, endpoint, timestamps, failure reason and sticky verification. No message bodies, recipient addresses, signing secrets or provider credentials are shown. The page is read-only and cannot clear trust or trigger a downgrade.

## 2026-10-19: Shared inbound abuse screening and optional automatic AI

Why: SMIP authenticates a sending domain, not its intentions. The user requests rate limits, reputation and complaints, spam quarantine, scanning, impersonation warnings, unknown-sender approval and automatic AI screening with a settings opt-out. Attach one screening record and durable job to the shared intake transaction, before any received message appears in Inbox; retain the existing signed-receipt/deduplication boundary. Use workspace-local sender/domain counters and complaint reputation, with separate verified-SMIP and unverified-relay identities. Never create a global blacklist from one workspace's feedback.

The official LLM pack classifies bounded, quoted untrusted mail without tools or link visits, using the configured model. A per-workspace hourly budget bounds automatic usage. Required failures and exhausted budgets hold mail; incomplete/invalid model output is never a clean verdict. Static findings and private ClamAV whole-MIME scanning remain independent of AI. The included nonroot ClamAV Compose service has no public port or application storage mount and updates signatures through FreshClam. Store no model credentials in messages/jobs. Human release is explicit and audited; it cannot bypass pending required checks or a positive antivirus result. Existing email is visibly unassessed until explicitly rescanned. See docs/mail-protection.md for limits and operational requirements.


## 2026-10-19: Reject the first free pretrained email classifier after measured evaluation

The user requires a separate incoming-mail classifier with no paid API/training dependency, a retained Mail settings toggle, and a hard 1-vCPU/1-GiB benchmark before integration. The pinned Apache-2.0-declared DistilBERT candidate fits the resource limit but fails quality gates: INT8 flags 9/32 authored legitimate emails and 6/100 publisher legitimate emails; FP32 retains the major failures. Both miss all four long-tail phishing challenges despite complete overlapping-window processing. Do not activate or bundle this candidate. Preserve the research-only benchmark and rejection evidence in docs/mail-classifier-evaluation.md; no serving endpoint or intake integration is added by this evaluation. Publisher test data is not independent validation, and the corpus/weights are not redistributed. Future model selection must review license/provenance, independently measure false positives/recall, and retain failure quarantine without assistant fallback.

## 2026-10-19: Keep local mail models disabled after quality failures

Why: Licensed three-class training and AntiSpamInstitute evaluation fit their measured resource limits but fail spam separation, legitimate-mail false positives or phishing challenge gates. Preserve the workspace toggle and assistant separation; do not activate candidates based on aggregate accuracy or memory fit. See docs/local-mail-training-evaluation.md and docs/antispaminstitute-evaluation.md.

## 2026-10-19: Reject the locally fine-tuned Llama 1B checkpoint after constrained CPU evaluation

Why: The user authorized local Mac training and 2-vCPU/2-GiB serving tests, with accuracy prioritized over screening latency. The corrected three-class MLX QLoRA pipeline completed 100-step timing pilots and a fixed 600-step run, but the exported Q4 checkpoint falsely flagged all 32 legitimate controls and separated only 9/20 ordinary spam cases despite detecting 44/44 phishing cases. Retain the Mail toggle and assistant separation; do not activate or bundle this artifact. Preserve original timings and the explicitly relaxed latency preference. See docs/llama-local-training-evaluation.md.

## 2026-10-19: Central administration of multiple teams and domains

Why: One self-hosted installation and one administrator manage all teams. Bind exact domains exclusively to a workspace, encrypt domain-bound provider credentials and SMIP seeds, route requests by configured Host and preserve membership checks. Administrator assignment is ownership proof; no delegated SaaS domain claiming or mandatory TXT challenge. Managed mail uses the durable no-downgrade outbox and never inherits another team's or deployment credentials. DNS, certificates and server-wide account recovery remain operator infrastructure.

## 2026-10-19: Keep class-only Llama v2 disabled after constrained CPU regression

Why: The corrected one-decision three-class objective trained successfully and eliminated legitimate-mail false positives on this fixture, but the Q4 CPU service detected only 22/44 phishing cases and failed instruction/tail gates and conservative memory headroom. Native same-corpus scoring reached 41/44, below target, and fusion probes preserved native predictions; export/runtime parity remains unresolved. Retain the Mail toggle and assistant separation, preserve the unchanged quality gates, and do not activate or redistribute weights. See docs/llama-classification-v2.md.

## 2026-10-19: Preserve class-only Llama CPU accuracy with explicit precision and bounded serving state

Why: The unchanged v2 adapters agree between Mac and unquantized CPU probes, while Q4 loses phishing detections even on exact Mac tokens. Q8 restores the diagnostic decisions and reaches 42/44 in the first exposed regression, without changing training or quality gates. Freeze the template date and Go evidence encoding, disable weight repacking, and explicitly disable the runtime RAM prompt cache rather than accepting its 8-GiB default under a 2-GiB service cap. Keep every experiment and resource failure visible, and keep the classifier disabled unless independent quality and resource validation permits release.

The final stateless Q8 run passed all existing pilot gates: 42/44 phishing, 0/32 legitimate false positives, 20/20 spam, 8/8 instruction and 4/4 tail challenges, with 1.47 GiB peak and no memory-limit events on 2 vCPU / 2 GiB. Keep production disabled pending fresh independent validation; see docs/llama-cpu-parity.md.

## 2026-10-19: Keep Rspamd and Codex evaluation separate from activation

Why: The user authorized Codex instead of further local-model inference. A blinded 33-item batch improved review but the combined pilot retains one local false positive and four phishing-as-spam labels, so unchanged acceptance gates do not permit activation; preserve the Mail toggle and recorded evidence without switching the ordinary assistant provider.

Touches: scripts/mail-rspamd-evaluation, docs/rspamd-codex-evaluation.md

## 2026-10-19: Ship Postfix and Rspamd together with durable Junk corrections

Why: The user explicitly requested shipment with user-correctable filtering and Rspamd in the Postfix container. Keep Valkey statistics persistent and team-scoped, serialize reversible feedback through the jobs pack, and return mail to Inbox independently of learning availability while retaining malware and approval gates.

Touches: deploy/postfix, deploy/compose.yaml, internal/mailabuse, internal/rspamd

## 2026-10-20: Consolidate the default deployment into four bounded containers

Why: The user requires a 4 GiB total host budget. Reuse one persistent Valkey with distinct logical databases, serialize ClamAV signature reloads and scans, bound database and document concurrency, and co-locate the SFU with the application. Keep independent-process supervision, non-root app/media workers, private service ports and persistent volumes; retain the separate deployment as an operator alternative.

## 2026-10-20: Separate Thura profile definitions from deployment-platform orchestration

Why: The user has a dedicated Lidza-deploy session and explicitly assigned platform work there. Thura owns resource catalog and Compose overrides, then the application manifest and real integration tests against the published platform contract. Reuse managed PostgreSQL, preserve queues/learning and avoid a second deployment implementation here.

## 2026-10-20: Consume Deploy's bounded stack contract and bootstrap managed settings

Why: Deploy owns managed PostgreSQL and stack lifecycle. Thura supplies `deploy/lidza.stack.json`, three service definitions and tested image pins, with the database attached by Deploy rather than Compose. Seed only catalogued operator environment settings into encrypted setup drafts so managed storage and integration origins can pass the real wizard without environment conflicts. Permit private HTTP integration origins only through an explicit operator allowlist; keep public HTTPS/WSS, probe and publication requirements unchanged.

## 2026-10-20: Keep installation credentials out of the distributable source

Why: Actual Deploy preflight rejected the initial scaffold ciphertext because its original key is unavailable. Shipping one developer's encrypted credentials makes every fresh self-hosted deployment depend on that developer's key. Preserve the original ciphertext in Git history and a private local backup, remove it from distribution, and ignore local sealed credentials. Fresh installations use their own backed-up master key; existing installations must preserve theirs. Do not weaken Deploy's decryption checks when an operator supplies a sealed file.

## 2026-10-20: Declare configuration ownership for first-install deployment

Why: Deploy's generic production preflight otherwise requires mail and AI settings before Thura's wizard can collect them. Use the app-owned configuration contract from Lidza Deploy PR #20: master key is required at deployment, sender/provider are setup-owned, and AI is optional. Keep infrastructure requirements, original-key decryption, setup publication probes and established-release readiness strict; never supply dummy providers to start setup.

## 2026-10-20: Give fresh installations stable storage namespaces

Why: Multiple Thura installations may share an S3 bucket, so the common app name is insufficient. First-account setup seeds `thura/<server-setup-uuid>/` and preserves it across draft resets. Explicit operator prefixes and existing published snapshots, including empty prefixes, retain their original locations. Continue freezing storage after publication and require prefix-scoped bucket permissions; restoration keeps its namespace and independent clones require an explicit migration.

## 2026-10-20: Require the complete core feature set before setup publication

Why: The user explicitly requires every previously optional feature before publishing. Add encrypted AI provider/model setup and require Matrix, Collabora, LiveKit and both SMIP transports alongside mail/storage. Keep partial draft saves, existing snapshot activation and user-controlled mail screening settings; never invent a peer, call a paid model during a form save or label configuration validation as an end-to-end connection test. Existing AI Settings changes must survive restart of a wizard-configured installation. Matrix and model-service resources remain outside the compact four-container measurement.

## 2026-10-20: Deliver standard mail-operator addresses to the initial administrator mailbox

Why: The first administrator must receive mail-server operational notices. Create exact persistent aliases on the initial inbox domain, route Postfix and SMIP to the initial workspace mailbox, preserve original recipients and ordinary abuse screening, and refuse collisions rather than taking another mailbox's address. This retains workspace mailbox permissions and does not introduce external forwarding or catch-all receiving.

## 2026-10-20: Correct the fresh-storage namespace identity

Why: The setup row uses a fixed singleton ID in every database, so it cannot identify an installation. Generate an independent random UUID on first-account creation and persist the resulting prefix. The user explicitly approved correcting the erroneous test; verify two independent setup databases have distinct prefixes, while retaining reset/override and shared-bucket assertions. Preserve all existing saved prefixes rather than moving files during upgrade.

## 2026-10-21: Distribute native runtime images for both server architectures

Why: The production AMD64 deployment attempted to run Collabora's ARM64 child manifest and the editor restarted continuously. Pin the immutable vendor index that includes both AMD64 and the same tested ARM64 child. Check actual registry indexes for every distributed pinned runtime in CI, rejecting single-platform children even when local emulation could mask the mistake. Keep historical ARM64 acceptance distinct from native AMD64 runtime verification.

## 2026-10-21: Generate SMIP email identities in guided setup

Why: The server wizard exposed signing seeds and validity timestamps as a raw JSON password field. Replace that field with an inbox-domain control; generate the identity once during the administrator-gated, revision-locked save and keep it in the existing encrypted snapshot. Render only public metadata and exact DNS record names/values. Preserve existing identities and advanced trust settings, reject accidental domain replacement, retain operator environment compatibility and make direct TLS requirements explicit without claiming successful DNS/peer verification.

## 2026-10-21: Private inbox ownership and deployment-managed service reconciliation

Why: Personal mail must be owner-scoped across Loop and all mail APIs, not merely filtered in the inbox UI. Reserve private inboxes before invitation delivery and activate ownership transactionally; backfill configured teams without stealing existing addresses. Reconcile only missing deployment-owned settings and preserve operator choices and keys. Bundle private Matrix and optional small local Ollama inside the four-container profile, consuming Lidza-deploy v2 resource budgets and managed PostgreSQL. Require seven real setup probes; keep SMIP transport publication blocked until a released framework contract proves it. See docs/managed-services.md; expanded 4 GiB runtime acceptance remains in progress.

## 2026-10-21: Pack cache added

Why: Use the official shared Valkey cache counter for atomic gateway-evidence nonce claims across replicas; reuse the existing private mail-container Valkey without another container.

Touches: lidza.json, packs.go

## Automatic, compact setup review and selection controls (2026-10-21)

Review checks the saved draft automatically, one service at a time to avoid
memory spikes on the minimum profile. A transaction on the setup row reuses the
latest matching attempt across tabs; only expired successful results renew
automatically. Failed and uncertain attempts never renew automatically, even
when old. Retry is explicit, intent IDs remain durable, and publication still
requires all seven fresh successful checks. The main page shows seven status
rows, publication and expandable failure details; history and deployment notes
stay collapsed. This supersedes the earlier type-to-confirm provider-check UI.
Timezone lookup uses bundled public-domain IANA zone.tab names, and backup
retention uses presets while retaining existing saved plans. A retention choice
records the plan; it does not claim to configure or execute deployment backups.

## Deployment-authenticated original TLS evidence (2026-10-21)

Upgrade Lidza to v0.1.125 and Go to the patched 1.27.3 toolchain. The published
gateway package verifies the original client transport across Caddy and the
agent using a separate mutual-TLS listener, pinned gateway keys, exact app
authorities and shared Valkey nonce claims. Both HTTP and private listeners
protect all SMIP routes and the setup transport challenge; forwarded headers
or backend TLS alone cannot establish original TLS 1.3. Partial deployment
configuration fails startup. Ordinary service HTTP and authenticated private
health checks remain available. The upstream Deploy gateway opt-in is still
unreleased, so this adapter alone does not establish production transport
acceptance or permit publication of the current HTTP-only deployment.

## Recover repeated setup failures and guide cloud storage (2026-10-21)

A retry may finish with the same `failed` state. Refresh its status, durable
attempt ID, next intent, controls and details regardless of a state transition;
retain row/control identity and expanded details rather than replacing the row.
Fetch deadlines and read-only recovery prevent a network loss from leaving a
permanent Checking state or replaying a submission. Keep a three-check budget for
mail/paid AI; allow thirty connection checks per fifteen minutes for other
services so troubleshooting is practical without removing abuse bounds.

Add AWS S3, DigitalOcean Spaces, Google Cloud Storage and Custom profiles to the
encrypted wizard. Derive canonical endpoints/signing regions on both client and
server, use region selections and provider-specific credential labels, retain
existing custom settings and unique prefixes, and clear saved credentials across
vendor boundaries. Use only the official storage pack, with no vendor SDKs. Real
cloud accounts still require the existing live write/read/stat/list/delete probe.
See docs/server-setup.md for primary provider references and test boundaries.

### Persist safe setup check diagnostics
Failed checks retain a bounded classification of the failing operation, HTTP status/provider code, network/TLS/filesystem cause and check ID in PostgreSQL. Review, history and replay show the same diagnostic after refresh. Raw provider bodies, signed URLs and credentials never enter that field; unknown errors direct the administrator to logs with the check ID. Existing attempts without diagnostics explicitly explain that a new retry is needed.

### Enable released protected deployment transport for SMIP
The v2 deployment manifest now declares /api/v1/smip and /api/v1/setup/transport as protected prefixes using Lidza-deploy v0.2.103's released gateway contract. Agent and control panel must both be upgraded and the host's authenticated Caddy-to-agent ingress configured before deploying this manifest. The existing SDK v0.1.125 adapter verifies original TLS 1.3 independently of backend TLS, with exact authority and shared replay claims. Port 3001 stays private; deployment generates credentials. Ordinary forwarding headers cannot satisfy publication.

### Public document origin follows configured HTTPS behind private HTTP hops
Collabora's bootstrap downgraded wss to ws because the app saw the Docker peer as HTTP and only recognized loopback forwarding. Build document browser origins from the operator-configured APP_URL scheme when it is HTTPS, retaining the incoming approved hostname. This is browser URL policy, not original-client TLS proof; SMIP still requires the separate verified gateway. Genuine local HTTP development retains its ws bootstrap. Never weaken browser mixed-content protection or expose the private document service.

## 2026-10-22: Hold direct-provider mail after one submission

Why: The direct provider path recorded a provider error as failed and let the job retry it, resending a message a timed-out provider may already have accepted, and a crash after a successful send left it queued for another copy. It now commits a delivery_uncertain marker before the single provider call, like the SMIP outbox, and records sent, delivery_blocked (a reply refused it) or delivery_uncertain (no reply) afterwards; only queued items enter delivery and nothing is retried automatically. The reason is kept on the item because this path has no per-recipient delivery rows.

Touches: internal/mailbox/mailbox.go, mail_item.delivery_reason

## 2026-10-22: Transmission-level hold for the SMIP mail sweep

Why: The dispatch sweep selects transmissions by the earliest due recipient, so a transmission that cannot progress at all (team identity disabled, domain suspended, setup unpublished, planning failing) needs its own next_attempt and reason on mail_transmission: pushing the recipients' next_attempt would overwrite route state, and leaving updated_at untouched kept fifty such rows at the head of the queue for every other team.

Touches: internal/smipmail/outbox.go, db/queries/team.sql, mail_transmission

## 2026-10-22: Admin page SMIP peers

Why: The server administrator pairs SMIP/0.1 chat/file peers on an admin page instead of editing the sealed SMIP_CONFIG JSON: it fetches a peer's signed identity document over the SSRF-safe TLS 1.3 client, shows the key fingerprints for an out-of-band read-out, stores trust only after the operator ticks the verification box, and revokes per domain. It reads and writes smip_peer rows for this server's identity (all peers, no workspace scope), shows the server's own public keys and never the seed, and audits propose, pair, discard and revoke.

Touches: internal/federation/admin.go, app/admin/smip-peers.html, smip_peer

## 2026-10-22: SMIP/0.1 peers in the database, merged with the sealed JSON

Why: Trusted peers used to live only in the frozen SMIP_CONFIG and needed a restart of every node to change. Peers paired on the admin page are stored in smip_peer and merged with the JSON at request time (Gateway.Trust): per key ID the database wins, a key revoked in either source is revoked, a revoked key is never re-trusted (the peer rotates), and a domain keeps a sending endpoint only while it has an unrevoked key. There is no cache, so a pairing or revocation takes effect on the next packet or dispatch attempt on every node; the JSON stays supported for existing deployments and private CA bundles.

Touches: internal/federation/peers.go, internal/federation/gateway.go, smip_peer

## 2026-10-22: SMIP private-deployment trust in the database, merged per request

Why: Pinned SMIP/0.2 mail origins and the private CA bundle shared by SMIP/0.1 and SMIP/0.2 are set on the SMIP peers admin page instead of sealed JSON that needed a restart: smip_pinned_origin and smip_ca_bundle (PEM certificates only, every block parsed, bounded, never a browser-chosen file path) are read on every discovery, delivery, pairing fetch and status probe and merged over the JSON origins and caFile, the saved value winning, so a change applies on the next request on every node; the parsed pool is reused only by content hash. Changes are audited in the same transaction, certificate verification is never disabled and a frozen recipient route still never switches endpoint.

Touches: internal/smiptrust, internal/smipmail/discovery.go, internal/federation/gateway.go, app/admin/smip-peers.html, smip_pinned_origin, smip_ca_bundle

## 2026-10-22: SMIP DNS status loads after the page

Why: Each uncached SMIP status can take up to six seconds, and checking every team domain inside the team-setup response blocked the page. The status moved to its own server-administrator route per domain (and an administrator-only setup JSON endpoint for the wizard, with a no-script inline recheck), keeping the one-minute cache and bounded timeouts; the page shows Checking until it answers and says the check could not run when the request fails, never a fabricated pass.

Touches: handlers/teams.go, src/components/TeamSetup.tsx, internal/setup/smip_status.go, internal/setup/admin-controls.js

## 2026-10-28: Sender authenticity from SPF/DKIM/DMARC; forwarded mail judged by its forwarder

Why: The developer requires authenticity to come only from SPF and DKIM and the AI to stop investigating forwarding chains. Managed Postfix passes the SMTP client IP, HELO and envelope sender in a v2-signed X-Thura-Envelope relay header; Thura stores them and passes them to its own Rspamd scan, reads only Rspamd's R_SPF/R_DKIM/DMARC symbols (never message Authentication-Results headers), persists the result on mail_screening and gives it to the model as the complete authenticity answer, with a prompt limited to the forwarder and the message's own risk. Reputation, rate limits and approval keep their intake-time smip/unverified identities because DMARC authenticates a domain, not a mailbox. See docs/mail-protection.md.

Touches: deploy/postfix, internal/rspamd, internal/mailabuse, internal/mailbox, internal/assistant/mail.go, mail_screening
## 2026-10-28: Outgoing mail carries a sender name

Why: Gmail and other clients showed Thura mail as a bare address. Each mailbox gets an optional senderName; when empty, a private mailbox sends under its owner's auth profile name and a shared one under the workspace name, else the bare address. The mailbox name is not used: it holds internal labels such as 'Team mail'. The From is built with net/mail.Address so commas, quotes and non-ASCII stay one valid address; SMIP still compares only the plain address with the envelope sender, rejects decoded names with control characters and re-encodes the name in the stored MIME copy.

## 2026-10-28: Pinned labels per member, and a Real person system label decided by headers, then the screening model, then workspace history

Why: The user asked for pinned labels in every app sidebar and a default-pinned Real person label for mail. Pins are a per-member label_pin row (workspace, subject, label, app or all, position, pinned) so pinning never changes another sidebar; a stored pinned=false row is an unpin, which lets a system label be pinned by default without a row per member. Real person is a workspace system label (mail_label.system_key, unique per workspace, created lazily, not deletable). Deterministic headers (List-Unsubscribe, Auto-Submitted, Precedence bulk/list/junk, no-reply senders) win over the model because the email is untrusted and could claim to be human; the model answers senderKind inside the existing screening call rather than a second call; without a confident answer the sender counts as a person when the workspace wrote to that address or saved it as a contact. Only new mail is classified, and spam is tagged only after release. Calendar, Contacts and Chat list routes gained ?labelId= server-side filters; Drive already lists labels per file and filters on the client.

## 2026-10-29: A trusted sender counts only when its message authenticates

Why: The developer requires that 'Sender approved' trust later mail only when it passes SPF/DKIM/DMARC, and that no-reply senders never skip checks. Relay trust is keyed on the bare From address, so a forged From used to satisfy the unknown-sender gate. A trusted reputation now satisfies the gate only for a message whose own sender is verified (SMIP, or DMARC pass / aligned SPF / aligned DKIM, read from Thura's Rspamd scan); at intake only SMIP proves it, so trusted relay mail stays pending until the worker has the result, and without Rspamd (not checked) approval is required as for an unknown sender. A checked failure on a trusted or member address adds the danger finding trusted_sender_unverified (risk 100). Approve sender also sets mail_screening.sender_approved on the message it was used on, so an administrator's approval of a message that cannot be verified still lets that one message be released without making later unverified mail known. Identities stay smip:/unverified: per the earlier sender-authentication decision. The Real person header rules only classify person vs automated and exempt nothing. See docs/mail-protection.md.
## 2026-10-29: Formatted mail by default, with Markdown for text-only mail

Why: The user asked for the formatted view as the default and for Markdown alerts to render. The reader opens formatted; the toggle switches to the exact original text for as long as the message stays open, and no preference is stored in the browser. A message without an HTML part (or whose HTML part is only its text wrapped in one <pre>) is rendered with marked 18.1.1 (MIT, pinned exactly): GFM tables and strikethrough, breaks on, raw HTML escaped as text, setext headings off so signature dashes stay text, modest heading sizes. Real HTML parts never go through Markdown. The output passes the same DOMPurify passes (with an explicit tag allowlist, no href/style/class/data attributes), the same CID-only image substitution, the same sandboxed srcdoc and CSP as HTML mail; links keep their text and lose their address. The srcdoc frame inherits the app CSP, which had been silently blocking the reader's inline stylesheet; app/start.go now admits the two fixed reader stylesheets by SHA-256 hash, so tables scroll in their own box, code wraps, the body font is proportional and dark mode follows the app. The plain view keeps whitespace (pre-wrap).

## 2026-10-31: Collapse the mail screening panel; render Markdown inside pre blocks of HTML mail

Why: The user found the protection panel too noisy: a reader needs to know whether the mail is safe, and one click shows the rest. The panel opens collapsed to one verdict row with a Details disclosure (hidden attribute, aria-expanded/aria-controls); held mail keeps its hold reason and Not spam/Release in that row; notices, learning state and errors stay outside the details so an action's result is never hidden. The expanded state lives in component state keyed by message (no localStorage). Real mail with a brand header plus a Markdown report in a <pre> still showed raw Markdown, because only HTML that is nothing but one <pre> of the text part was read as Markdown. Now each <pre> of an HTML part whose text is strongly Markdown (a '# ' or '## ' heading plus a GFM alignment row, or headings at both levels) is replaced by the same marked rendering and DOMPurify allowlist as text-only mail; shell comments (one heading level, no alignment row) and shebang scripts stay code. 'A second heading' is read as a heading at the other level, because a script with two '# comment' lines would otherwise convert. Monospace pre-wrap divs are not handled: the server's reader HTML (ReaderHTML) strips every style attribute, so the client cannot see them. htmlStyle gained scoped [data-markdown] rules and its CSP hash in app/start.go changed with it.

## 2026-10-31: Fit mail AI evidence to a budget and deliver verified clean mail when the model fails

Why: A long legitimate alert from a verified no-reply sender was held because the 24,000-byte AI input check refused it and any AI error held the message. The evidence is now fitted within assistant.MailScreeningInputLimit (60,000 bytes: text first, HTML only as visible text and links, long bodies cut to head and tail, marked Truncated), and when the model gives no verdict a verified sender with clean Rspamd/antivirus, no danger finding and a score under the threshold is delivered with AI state unavailable and retried by delayed jobs; unverified senders, uncertain verdicts and the budget deferral keep holding; on delivered mail only a late danger verdict (spam, phishing, malware or a risk at the threshold) moves it to Spam as a rescan would, while a late uncertain verdict leaves it in the Inbox with an info finding (developer decision).

Touches: internal/assistant/mail.go, internal/mailabuse/evidence.go, internal/mailabuse/worker.go, internal/mailabuse/review.go, src/components/MailProtection.tsx, docs/mail-protection.md

## 2026-10-31: SMIP streams move from Chat to owner/admin Settings

Why: A regular member saw the SMIP review panel (four free-text fields, outgoing packets, import) at the bottom of Chat with nothing they could do there. Bindings are workspace-scoped and owner/admin-authorized (the SMIP peers admin page is server-wide), so the panel moved to Settings → SMIP streams, listed only for owners and admins; GET /bindings now refuses members like POST and DELETE already did. It shows one setup pointer when SMIP is off and a pairing pointer when no peer is paired. The server lists paired peers with an unrevoked key and the workspace's shared mailboxes at the SMIP domain, so peer and local recipient are selects; stream and sender name stay validated free text because a peer does not publish them. Inbox, outbox and import routes keep their member access for the API; Chat keeps its small, general Matrix server-readable notice.

Touches: src/components/SmipSettings.tsx, src/components/LiveChat.tsx, src/components/WorkspaceSettings.tsx, internal/federation/review.go, schema.lidza SmipBindingList
## 2026-10-31: Default the LiveKit URLs instead of requiring them

Why: A real deployment failed with every LiveKit setting present. LIVEKIT_PUBLIC_URL now defaults to wss://<APP_URL host>/rtc (the stack's /rtc route), LIVEKIT_SERVER_URL to http://127.0.0.1:7880 only when deploy/compact runs LiveKit beside Thura (THURA_BUNDLED_LIVEKIT), and an empty process variable no longer hides a saved setting (Compose passes it through empty). An explicit value always wins. The CSP follows the settings, rechecked at most once a second, so admin-page changes need no restart.
## 2026-10-31: Labels are views across folders, not filters on the current folder

Why: The user asked for Gmail labels: clicking a label showed only that label's messages in the current folder (Sent stayed Sent). Now ?labelId= without ?folder= lists the label's messages from every folder of the mailbox, newest first, through a separate ListLabeledMailPage query with the folder listing's cursor, search and workspace check; Spam and Trash stay out unless includeSpamTrash=true (the Mail all=1 toggle), as in Gmail. Folder and label are mutually exclusive in the Mail and Drive URLs, so a folder click clears the label and a label view remembers no folder; ?folder= with ?labelId= is kept for API callers. Drive already lists the whole workspace, so its label view needs no new route; Calendar keeps filtering the selected calendar (a cross-calendar label view is left for later) but changing calendar now clears the label.

Touches: db/queries/mail.sql, handlers/mail.go, src/components/LiveMail.tsx, src/components/LiveDrive.tsx, src/components/LiveCalendar.tsx, src/lib/app-view.ts

## 2026-10-31: Members see member wording, not operator wording

Why: An audit found members reading admin forms and operator text (setting names, Postfix/Rspamd/ClamAV/SMIP, Matrix/LiveKit/Collabora errors, provider delivery replies, storage keys). Server: provider errors go through internal/platform/providererr; Meet's unavailable reason only for setup.Allow; mail views drop configPrefix, providerId, rawKey and externalId (nothing reads them; the relay ingress keeps them) and give members a plain delivery reason and recipient state while owners and admins keep the provider text and SMIP route (MailDetail.canManage); AI settings hide provider and model from non-administrators. Developer decisions enforced on the server: a shared mailbox's sender name and signature change only for workspace owners and admins (a private mailbox stays its owner's), and only owners and admins delete a workspace label while any member creates and applies one; the Real person system label stays undeletable. The UI hides what the server refuses: no AI or protection form, no Teams and domains category (setupStatus.administrator), a disabled shared-mailbox form with a note, no label delete.
## 2026-10-31: SMIP inbox, outbox, import and queue routes for owners and admins only

Why: The developer decided the whole SMIP workspace API is operator plumbing, matching the Settings → SMIP streams screen: listing and reading the inbox, importing a file, queueing a send and listing the outbox now require owner/admin (workspace.RequireManager, or the workspace-locked role check), and members get 403. The dispatch worker still rechecks only that the originating actor is a current member before an attempt.

Touches: internal/federation/review.go, internal/federation/send.go, tests/smip_stream_access_test.go

## 2026-11-01: Block SMIP sends from a requester demoted below admin

Why: Queueing is owner/admin only, so the developer decided a send queued by an admin who is later demoted to member must not go out. Before each attempt the dispatch worker rereads the requester's workspace role under the workspace lock and blocks the packet with role_revoked (after membership_revoked, before the binding checks), before any network contact; another owner or admin's resume keeps the original requester and is blocked again.

Touches: internal/federation/dispatch.go, tests/smip_role_test.go

## 2026-11-01: SMIP chat and files trust partner servers by discovery, like SMIP email

Why: The developer decided manual operator fingerprint pairing is not good practice: a chat/file partner is trusted once its domain verifies through _smip.<domain> TXT and its signed smip-pairing/1 identity fetched from https://smip.<domain> over verified TLS 1.3, through the same code as mail (smipmail.Registry, extracted from Gateway.Resolve: SSRF-safe client, pinned origins, CA bundle, sticky everVerified, capacity). The v0.1 and v0.2 documents stay separate signed documents on one origin (different version, profile and endpoint fields, and separate SMIP_CONFIG/SMIP_MAIL_CONFIG keys), so neither wire format nor key changes; one registry table gains a profile column and one admin view, SMIP domains. Key continuity is the mail rule: trust is the current verified document, so a rotated key is accepted only once a fetched valid document publishes it. A pinned partner (smip_peer or JSON peers) replaces discovery for its domain, including revocation, and existing pairings keep working unchanged.

Touches: internal/smipmail/registry.go, internal/federation/discovery.go, internal/federation/gateway.go, internal/federation/dispatch.go, smip_mail_domain, app/admin/smip-mail.html, app/admin/smip-peers.html

## 2026-11-01: External sharing policy defaults to Only listed domains with an empty list

Why: Trusting a server only proves the domain; owners and admins choose in Settings > External sharing whether external chat and file sharing are Off, Only listed domains or Any verified domain, with a validated domain list and per-request domain blocks that win in every mode. SMIP email accepts any verified sender, but chat and files reach people directly, so the safest choice is the default: nothing external is accepted or sent until an owner or admin saves a policy. The server enforces it under the workspace lock before storing a packet (refusals are the protocol's 403) and before every send attempt (policy_refused); changes are audited.

Touches: internal/federation/policy.go, smip_policy, smip_policy_domain, smip_blocked_domain, src/components/ExternalSharingSettings.tsx

## 2026-11-01: SMIP chat requests are accepted by their recipient, receiver-side only

Why: Workspace stream bindings no longer gate content reaching people: a packet to a local mailbox address opens a pending chat request (smip_conversation) that only the private mailbox's owner, or every member for a shared address (the Mail rule), sees and can accept, decline, mark as spam or, as an owner or admin, block the domain; declined senders are refused until accepted again in Settings. To avoid a wire change the receiving server stores the pending packet and acknowledges storage with its normal signed receipt; a pending request holds at most 20 packets and a workspace 1000 conversations. Members start chats by address and share Drive files subject to the policy and discovery; incoming files are saved to a chosen Drive folder or declined. Legacy stream bindings keep working as explicit allow-rules that only Off or a block stops, and the free-text stream authorization form is removed.

Touches: internal/federation/conversation.go, internal/federation/inbox.go, src/components/ExternalChat.tsx, src/components/LiveChat.tsx, src/components/SmipSettings.tsx, smip_conversation, smip_inbox, smip_outbox

## 2026-11-01: Admin page SMIP domains

Why: The SMIP email domains page became SMIP domains when chat/file discovery joined the registry: server administrators see, read-only, every smip_mail_domain row across local identities and both profiles (email smip/0.2, chat and files smip/0.1): partner domain, state, endpoint, timestamps, reason and sticky verification. No keys, documents' secrets, message content or provider credentials; it cannot clear trust or trigger a downgrade.

Touches: internal/smipmail/admin.go, app/admin/smip-mail.html, smip_mail_domain

## 2026-11-06: Hold FullCalendar at 6.1 and TypeScript at 6.0

Why: Dependabot's major group (#24) offered FullCalendar 7 and TypeScript 7. FullCalendar 7 is a rewrite: the separate daygrid, timegrid, interaction, list and luxon3 plugins become entry points of @fullcalendar/react on temporal-polyfill, @fullcalendar/luxon3 has no stable 7 release (it stops at 7.0.0-rc.0), and every fc-* class the calendar's CSS and the calendar e2e tests select (fc-toolbar-title, fc-next-button, fc-icon-chevron-left, fc-dayGridMonth-view) is gone, so moving needs a calendar rewrite and approved test changes; it stays on 6.1.22, the patch the minor group (#25) brings. TypeScript 7 (the native port) is outside typescript-eslint 8.72's supported range (typescript >=4.8.4 <6.1.0), which lidza check's eslint step needs; it stays on 6.0 until typescript-eslint supports 7.

Touches: package.json, src/components/LiveCalendar.tsx, e2e/calendar-toolbar.spec.ts, e2e/calendar-navigation.spec.ts

## 2026-11-14: Keep holding FullCalendar 7 and TypeScript 7; @types/node stays on 22, Playwright on 1.64

Why: Re-checked 2026-11-14 with Līdza v0.1.139. typescript-eslint 8.72.2 (latest) still supports typescript >=4.8.4 <6.1.0, so TypeScript 7 would break lidza check's eslint step; TypeScript stays on 6.0.3. FullCalendar 7.1.5 removes @fullcalendar/luxon3 (no stable 7 release; formatting moves to @fullcalendar/format-luxon3 and zones to Temporal) and drops the fc-* toolbar classes the calendar CSS and e2e tests select, so moving needs a calendar rewrite and approved test changes; it stays on 6.1.22. @types/node 26 is held at 22 because the runtime (Dockerfile node:22, CI node-version 22) is Node 22; its types must match. All other npm packages are at their latest within the current major (marked stays pinned exactly, now 18.2.0), except @playwright/test, held at 1.64.1: the Chromium 159 that 1.65.1 ships reports a computed `justify-content: flex-start` as "flow-start", which fails e2e/drive-browser.spec.ts (toHaveCSS flex-start) with no app change; moving needs an approved test change or a Playwright release that fixes it; Go is 1.27.4 (GO-2026-6859 net/http fix), pgx 5.13.0 and livekit/protocol 1.54.0 with no call-site changes needed.

Touches: package.json, go.mod, Dockerfile, deploy/compact/office.Dockerfile

## 2026-11-14: Installable app: service worker with network-first pages and an offline page

Why: The developer asked for a PWA. The worker (scripts/sw.js, written to dist/sw.js at build time with a precache list and content version) precaches only public hashed entry assets, icons and a static offline page, caches lazy hashed /assets/ files cache-first, never caches /api, /admin or any HTML page (so nothing per-user or private is stored on the device), and serves the offline page only when a navigation has no network. A new deploy waits until the member chooses Update available · Reload, so a draft is never lost to an automatic reload. The strict CSP is unchanged ('self' scripts, hashed styles); worker-src and manifest-src 'self' are named. The manifest, worker, offline page and icons are setup-gate public resources, and .webmanifest gets application/manifest+json.

Touches: scripts/sw.js, scripts/service-worker.mjs, public/, src/pwa.ts, app/start.go, app/pwa.go, internal/setup/gate.go

## 2026-11-14: Web Push through webpush-go with auto-generated sealed VAPID keys and a preference table

Why: Notifications use Web Push (RFC 8030/8291/8292) with github.com/SherClockHolmes/webpush-go v1.4.0 (MIT, the maintained Go implementation; no vendor SDK, no third-party service besides the browser's push service). VAPID keys are generated on first use and stored in push_vapid_key with the private key sealed by the master key, so no configuration is needed and every node and restart reads one pair; test mode alone falls back to a public test sealing key because lidza test --e2e hides the master key. Preferences are a small notification_preference table per workspace and member, not the auth pack's preferences, because the server must read every recipient's choice when an event happens and the pack only reads the signed-in account's document. Subscriptions are per workspace (push_subscription), deleted on 404/410 or when the member left. Endpoints must be https URLs of known browser push services and the dialer refuses private addresses (SSRF); loopback http is allowed only in test mode for the browser suite. Sending goes through the jobs pack, one job per device, 5 attempts. Payloads are bounded (80/140 characters), mail shows sender and subject only, external chat no remote text, and each carries an /app/ view-state URL. Matrix messages from other servers are not observed by Thura's server and do not notify.

Touches: internal/push, push_subscription, notification_preference, push_vapid_key, handlers/notifications.go

## 2026-11-17: Notification delivery diagnostics: per-device status, a 50-row decision log, synchronous device test

Why: A member who gets no notifications cannot see the server's logs, so the server keeps the answer where Settings can show it: each push_subscription records its last attempt, last delivery, last error in plain words (status and reason, network, VAPID, encryption, policy, job) and delivered/failed counts; a removed device (404/410, policy, former member) keeps why in push_removed_device until it subscribes again; and notification_log is a per-member ring buffer of 50 rows (pruned on insert) recording each decision at Notify/Wants/MailArrived (queued, delivered, failed, or skipped: people_only, open, spam, own, off) with only the kind and item link, never payload text. Only members with a device get rows, so shared-mailbox mail does not write for everyone. The give-up is detected by reading the running job's attempts (job.payload->>'delivery') because the jobs pack does not pass the attempt to handlers; the existing handler contract (5xx returns an error so the queue retries) is unchanged. The per-device Send test delivers in the request rather than through the queue, so the member sees the push service's answer at once and can tell a server failure from the phone holding it back. 'You had it open' is reported by the service worker through the focused tab (POST notifications/recent/{id}/open), since only the browser knows. The mail choice is a three-way radio over the existing mail + mailPeopleOnly columns, so no migration of data.

Touches: internal/push, push_subscription, push_removed_device, notification_log, src/components/NotificationSettings.tsx, scripts/sw.js

## 2026-11-23: Mail filters: per-mailbox rules that run when mail reaches the Inbox, filing under workspace labels

Why: Members asked for Gmail-style filtering that takes mail out of the Inbox into folders of its own. Labels are already cross-folder views that pin into the Mail sidebar, so a filter applies a label and archives rather than adding user-defined folders to the MailFolder enum; filters run in the transaction that puts a message in the Inbox (intake and screening release), never on held mail, and only move mail out of the Inbox. A shared mailbox's filters are its admins', and a deleted label cascades to its filters so mail is never archived into nothing.

Touches: internal/mailfilter, internal/mailbox/filters.go, mail_filter, internal/mailabuse, src/components/MailFilters.tsx, docs/mail-filters.md

## 2026-11-23: Push notifications: a tab must confirm before a push is skipped, devices re-register themselves, every kind is urgent

Why: Notifications kept failing on installed apps without any server error: the worker dropped a push whenever the browser listed a tab as focused on the view (stale for a backgrounded installed app, and a silent push makes Apple end the subscription), a subscription the browser or push service replaced stayed dead until the member noticed and turned it on again, and mail went out at normal urgency, which Android delays on an idle phone. The worker now asks the tab and shows the notification unless it answers in time (always on Safari and iOS), each visit re-registers a browser that had notifications on, and all kinds use Urgency high.

Touches: scripts/sw.js, src/pwa.ts, src/lib/push.ts, src/lib/use-push-sync.ts, internal/push/push.go, docs/notifications.md

## 2026-12-31: The mail reader fits its message, and the conversation shows inline

Why: The message frame had sandbox="", so the page could not read its height and the message scrolled inside a 300px box, unusable on a phone. sandbox="allow-same-origin" without allow-scripts lets the page measure it while scripts, forms and navigation stay off (the HTML is still sanitised twice and under the CSP); never add allow-scripts beside it. The conversation was one icon beside Reply; its messages now expand in place around the open one, which keeps its address.

Touches: src/components/MailReader.tsx, src/components/MailThread.tsx, src/components/LiveMail.tsx

## 2026-12-31: Replies are threaded by every message they name, then by the sent mail they answer

Why: API mail providers assign their own Message-ID and answer only their internal id, so a reply to a conversation started here names an id the mailbox never saw and began a new thread. Matching falls back to mail sent to that sender under the same subject within 90 days, only for a message that is a reply and names nothing known. Reading or starring no longer changes updated_at, which had moved read mail up the list with a new date.

Touches: internal/mailbox/threads.go, db/queries/mail.sql, mail_item
