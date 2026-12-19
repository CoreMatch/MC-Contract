# Gyllir socket transport v2

The v2 hello selects a public lobby or an already authorized transfer route. The [Enhanced successor](Online-Lobbies-and-Invitations.md#enhanced-exact-destination-transport) adds room-level selection directly through Gyllir.

Cascade and [standalone Avalon](../Cascade/Avalon-Lobby-and-Cascade-Transfers.md#authenticate-at-the-entry-point) can each verify an inbound game socket using their own service principal. A proxied Avalon relies on verified session forwarding. Both entry points use the same v2 framing.

For Gyllir use the TLS transport and bounded JSON framing from [Arena transport v1](../Cascade/RW-Arena-Transport-v1.md). On the verified TLS socket exchange the existing hello, challenge and ready shapes with `v: 2`. Errors also carry `v: 2`. The frame version is fixed for the life of that connection. Receiving another version ends the attempt.

The initial hello names the exact lobby returned by [the directory](../../api/openapi/armorial-rw-business.yaml#/paths/~1v1~1lobbies). A Cascade transfer hello also includes `previous_attempt_id`. The entry point generates an attempt ID and a random challenge independently for every socket. It registers the challenge digest with its configured Gyllir API before writing the challenge to the game connection. If registration fails, the attempt ends.

The injector approves through its own configured Gyllir API using its launch ID and bearer. The entry point consumes through its configured API using the original registration data. A 202 response means the client approval is still pending. The entry point sends ready only after successful consumption and returns the same socket to the native protocol. The ready frame carries the exact attempt ID and ports eligible for a subsequent transfer. Standalone Avalon advertises an empty transfer port array and accepts an initial hello for its local lobby. It requires a fresh initial proof for a new inbound socket. The ready frame conveys no reusable grant. A transfer creates a new socket and repeats the full proof. The bearer never enters a game frame.

Cascade can move an admitted Enhanced player between its lobby and a hosted Avalon child over the public game port. The socket proof uses the previous attempt and the advertised main port. Native preregistration then carries the opaque one-use transfer selector. Cascade checks the selector, previous attempt, bound player and exact hosted reservation before completing admission. The registered manager must use the lobby's native server UUID and Cascade checks the child's actual UUID during preregistration. A hosted room uses the same verified return path when it closes.

A source configured with `enhanced_with_normal` retains Normal as its directory default. When the publisher reports live Enhanced support, Gyllir advertises an alternate verification version in `GET /v1/lobbies?view=modes`. Updated injectors display a distinct Enhanced row for that same lobby and endpoint. They bind the confirmation to its mode and decline the connection if the mode disappears. The legacy directory views keep their existing rows and fields.

LAN and explicit host and port input use stock networking. In a Gyllir launch, [Direct Join resolves a stable lobby code](../../api/openapi/armorial-rw-business.yaml#/paths/~1v1~1lobbies~1resolve) before dialing in the resolved default mode. The v2 hello accepts the exact lobby and the authorized transfer forms above. A failed directory selection or transfer requires a new user action and keeps its selected verification mode.

## Standalone Avalon configuration contract

| Input | Binding |
| --- | --- |
| `standaloneGyllir.apiURL`, `coreURL`, `issuer` | The Gyllir HTTPS resource and issuer and the Core HTTPS entry point. |
| `standaloneGyllir.deployment`, `clientID`, `lobby`, `host`, `port` | The source's deployment ID, proof service client, lobby and advertised game endpoint. The proof service credential uses `rw_challenge_register` and `rw_challenge_consume` on the Gyllir resource. |
| `standaloneGyllir.certificate`, `privateKey` | The game TLS certificate and private key. The certificate must cover the advertised game hostname. |
| `standaloneGyllir.projection.listen`, `resource`, `backendID` | The loopback projection listener, HTTPS OAuth resource and backend identifier supplied in the Gyllir source. The HTTPS projection root routes the projection path to this listener. |
| `standaloneGyllir.projection.readerClientID`, `verifierClientID` | The Gyllir reader with `rw_lobby_read` on the projection resource and Avalon's Core introspection client with `ops.token.verify`. Use separate principals for the reader, verifier and proof service. |
| `AVALON_STANDALONE_GYLLIR_CORE_SECRET`, `AVALON_STANDALONE_GYLLIR_PROJECTION_SECRET` | The proof service and Core introspection client secrets, respectively. |
| `AVALON_STANDALONE_GYLLIR_IDENTITY_KEY` | A persistent 32-byte hexadecimal identity key. Retain it across restarts to keep effective player IDs stable. |

The Gyllir v2 source uses the existing `cascade_client_id` field for the entry point's proof service principal. For standalone Avalon set it to `standaloneGyllir.clientID`. The remaining bindings are the source's matching `deployment_id`, `lobby_id`, `host`, `port`, `backend_id`, projection root and reader resource and client. An Enhanced standalone source advertises no transfer ports.

When `standaloneGyllir` is configured, Avalon publishes discovery through its scoped Gyllir projection. The official publication adapter declines registration, update and removal on that entry, including automatic publication.
