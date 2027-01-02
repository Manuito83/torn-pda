# Optional TornHub chat

Sign in to your faction's TornHub in the PDA browser. Under **Chat settings →
Faction room → TornHub chat**, connect the same workspace by hostname. This is
off by default. Turn it off to remove the link. Existing Torn chat works without
a Hub account.

The integration uses the current workspace session, checks player and faction
identity and remembers only the host and tenant ID per account and faction.
Allowed hosts are hub.tri.ovh and single-label workspaces under tornhub.app.
The native client sends the Hub session only to the selected workspace. There
is no Torn API key exchange, userscript bridge or new push subscription.

Rooms appear as **TornHub · name**. The latest 30 lines, read positions and
permissions come from the Hub. New activity triggers a foreground refresh.
Use Read or Read all in the inbox to sync badges with your other devices.
A photo opens the original message in the linked workspace. Its caption
stays visible in PDA. Replies include a short preview when supplied by the
Hub. Plain @names use Hub mention alerts. Threads, slash commands, typing and
mention autocomplete are not supported. If the session expires, sign in again in the browser. The client
removes rooms on a failed sync and retries while active.

## Implementation and review

The adapter extends the existing Torn source and reserves the hub: namespace.
It filters room actions, leaves native messages and DMs on the original engine
and strips Hub previews from the saved inbox. A colon in a Hub ID also keeps it
outside the shared chat library's persisted player-room ID format. Connection
state is independent of the Torn socket. There is no new dependency.

The companion server exposes GET /api/chat/integration/v1/sync with an optional
channel query, POST /api/chat/integration/v1/channels/{id}/messages and POST
/api/chat/integration/v1/read. The existing /api/chat/ws?watch=1 accepts native bearer
authentication. Only message, edit, delete and read_cursor events trigger a
refresh. Hosts without last_unread_id use a temporary room snapshot for
inbox reads. If the unread count changes during that lookup, the app leaves
the new messages unread. The optional quote contains the author and excerpt,
or null when the original has gone away. The app keeps the normal Torn chat available if these routes
are missing.

Run `flutter test test/hub_chat_test.dart`. The public Torn engine is a stub.
Tests use its demo player with an in-memory Hub transport. On a private build,
verify opt-in and disconnect, live send and receive alongside an open Hub tab,
read-only rooms, sign-out, changing players, offline recovery and background
resume before release. Check that Hub content is absent from the saved inbox.
