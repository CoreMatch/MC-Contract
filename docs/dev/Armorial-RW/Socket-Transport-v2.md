# Gyllir socket transport v2

For private rooms, exact selections and hosted transfers see the [proposed Enhanced successor](Online-Lobbies-and-Invitations.md#enhanced-exact-destination-transport). A v2 lobby hello cannot express those bindings.

Cascade and [standalone Avalon](../Cascade/Avalon-Lobby-and-Cascade-Transfers.md#authenticate-at-the-entry-point) can each verify an inbound game socket using their own service principal. A proxied Avalon relies on verified session forwarding. Both entry points use the same v2 framing.

For Gyllir use the TLS transport and bounded JSON framing from [Arena transport v1](../Cascade/RW-Arena-Transport-v1.md). On the verified TLS socket exchange the existing hello, challenge and ready shapes with `v: 2`. Errors also carry `v: 2`. The frame version is fixed for the life of that connection. Receiving another version ends the attempt.

The initial hello names the exact lobby returned by [the directory](../../api/openapi/armorial-rw-business.yaml#/paths/~1v1~1lobbies). A Cascade transfer hello also includes `previous_attempt_id`. The entry point generates an attempt ID and a random challenge independently for every socket. It registers the challenge digest with its configured Gyllir API before writing the challenge to the game connection. If registration fails, the attempt ends.

The injector approves through its own configured Gyllir API using its launch ID and bearer. The entry point consumes through its configured API using the original registration data. A 202 response means the client approval is still pending. The entry point sends ready only after successful consumption and returns the same socket to the native protocol. The ready frame carries the exact attempt ID and ports eligible for a subsequent transfer. Standalone Avalon advertises an empty transfer port array and accepts an initial hello for its local lobby. It requires a fresh initial proof for a new inbound socket. The ready frame conveys no reusable grant. A transfer creates a new socket and repeats the full proof. The bearer never enters a game frame.

LAN and explicit host and port input use stock networking. The [planned Direct Join code flow](Specification-Draft.md#gyllir-directory-and-invitations) requires Gyllir resolution before dialing. It does not extend the v2 lobby hello to accept arbitrary room selectors. A selected directory row or authorized transfer that fails requires a new user action. It cannot retry as stock or switch to v1.
