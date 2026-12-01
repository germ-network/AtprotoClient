---
"@germ-network/atprotoclient": minor
---

Add `MockAS`, a mock OAuth authorization server, and give `MockPDS` one

`MockPDS()` is now its own authorization server, as a self-hosted PDS is: it answers the authorization server metadata and `/oauth/*` endpoints for its own `serviceUrl`. `MockPDS.withEntryway(_:)` instead puts a PDS behind a separate authorization server host, optionally shared between several PDSes.

The fix is the authorization server metadata's `issuer`. The protected resource metadata already named `serviceUrl` as the authorization server, but the metadata it pointed at had a hard-coded `https://example.com` issuer, which fails discovery's exact `issuer` match. The metadata is now built from the issuer, so the two agree. Mock hosts are now lowercased, since the issuer is the host's origin.

Only the metadata is served by default. Requests to the other advertised endpoints (`MockAS.Endpoint`) that a test has not scripted now throw `MockHTTPFetcher.Errors.unmockedRequest`, including on a self-hosted `MockPDS`, where they used to get an `InvalidRequest` 400. Other unknown `/oauth/` paths there get a plain 404. A test that goes past discovery has to script each endpoint it reaches (pushed authorization request, token, revocation) on `authorizationServer.fetcher`.

`MockAS` answers through a `MockHTTPFetcher` that always serves the metadata. Tests script the other endpoints on `fetcher` and read back what the client sent, using `url(for:)` with `MockAS.Endpoint` to address them. A router that has the raw request can pass it to `response(for:)`, and use `handles(_:)` to decide which requests are for the authorization server.

Other `MockPDS` changes:

- `response(for: BundledHTTPRequest, authedDid:)` accepts a raw request, for routers that already have one, so OAuth requests no longer pass through `XRPCRequestComponents`.
- `recordNotFoundStatus` sets the status a missing record is reported with, since implementations differ: the reference PDS sends 400, tranquil sends 404. The default is 400.
- Paths outside `/xrpc/` that the PDS does not serve now get a plain 404, instead of an `InvalidRequest` 400.
