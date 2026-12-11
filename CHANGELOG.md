# @germ-network/atprotoclient

## 0.16.0

### Minor Changes

- [#77](https://github.com/germ-network/AtprotoClient/pull/77) [`cffdd88`](https://github.com/germ-network/AtprotoClient/commit/cffdd8866a82229bd94715f06142b5ac40dcf8fb) Thanks [@germ-mark-llm](https://github.com/germ-mark-llm)! - Add the `AtprotoClientDNSSD` product with `Atproto.DNSSDTXTFetcher`, a `DNSTXTFetcher` that resolves through the system's DNS service on Apple platforms, with a per-lookup deadline and prompt cancellation. `Atproto.DoHTXTFetcher` gains an initializer that reads its providers from a closure at the start of every query. `init(fetcher:serverURLs:timeout:)` and `defaultProviders` are deprecated in its favour: a fixed Cloudflare-first list can't follow a provider becoming unreachable.

## 0.15.0

### Minor Changes

- [#74](https://github.com/germ-network/AtprotoClient/pull/74) [`c790402`](https://github.com/germ-network/AtprotoClient/commit/c790402544f9a54404068457d6562b077adec8b4) Thanks [@ThisIsMissEm](https://github.com/ThisIsMissEm)! - Add `MockAS`, a mock OAuth authorization server, and give `MockPDS` one

  `MockPDS()` is now its own authorization server, as a self-hosted PDS is: it answers the authorization server metadata and `/oauth/*` endpoints for its own `serviceUrl`. `MockPDS.withEntryway(_:)` instead puts a PDS behind a separate authorization server host, optionally shared between several PDSes.

  The fix is the authorization server metadata's `issuer`. The protected resource metadata already named `serviceUrl` as the authorization server, but the metadata it pointed at had a hard-coded `https://example.com` issuer, which fails discovery's exact `issuer` match. The metadata is now built from the issuer, so the two agree. Mock hosts are now lowercased, since the issuer is the host's origin.

  Only the metadata is served by default. Requests to the other advertised endpoints (`MockAS.Endpoint`) that a test has not scripted now throw `MockHTTPFetcher.Errors.unmockedRequest`, including on a self-hosted `MockPDS`, where they used to get an `InvalidRequest` 400. Other unknown `/oauth/` paths there get a plain 404. A test that goes past discovery has to script each endpoint it reaches (pushed authorization request, token, revocation) on `authorizationServer.fetcher`.

  `MockAS` answers through a `MockHTTPFetcher` that always serves the metadata. Tests script the other endpoints on `fetcher` and read back what the client sent, using `url(for:)` with `MockAS.Endpoint` to address them. A router that has the raw request can pass it to `response(for:)`, and use `handles(_:)` to decide which requests are for the authorization server.

  Other `MockPDS` changes:

  - `response(for: BundledHTTPRequest, authedDid:)` accepts a raw request, for routers that already have one, so OAuth requests no longer pass through `XRPCRequestComponents`.
  - `recordNotFoundStatus` sets the status a missing record is reported with, since implementations differ: the reference PDS sends 400, tranquil sends 404. The default is 400.
  - Paths outside `/xrpc/` that the PDS does not serve now get a plain 404, instead of an `InvalidRequest` 400.

- [#75](https://github.com/germ-network/AtprotoClient/pull/75) [`e585391`](https://github.com/germ-network/AtprotoClient/commit/e585391736bb597df9c293636ef0960aa16bdcd4) Thanks [@germ-mark](https://github.com/germ-mark)! - Require Swift 6.3 (swift-tools-version 6.3).

### Patch Changes

- [#72](https://github.com/germ-network/AtprotoClient/pull/72) [`1099735`](https://github.com/germ-network/AtprotoClient/commit/1099735fda538b1bdb4fa3f3c09164aa8805c702) Thanks [@ThisIsMissEm](https://github.com/ThisIsMissEm)! - Bump minimum iOS version to 18

  This matches the minimum iOS version used by oauth4swift, which this package depends on.

- [#74](https://github.com/germ-network/AtprotoClient/pull/74) [`c11d209`](https://github.com/germ-network/AtprotoClient/commit/c11d209e397e8fddc03da493b4eeb5ddb203e35a) Thanks [@ThisIsMissEm](https://github.com/ThisIsMissEm)! - `XRPCRequestComponents.constructUrl` no longer appends a bare `?` to the URL when there are no query items

## 0.14.1

### Patch Changes

- [#69](https://github.com/germ-network/AtprotoClient/pull/69) [`eada7cc`](https://github.com/germ-network/AtprotoClient/commit/eada7cc948de59a46aa78d27157cea710b090c86) Thanks [@anna-germ](https://github.com/anna-germ)! - `callExpectingOptional` reads a 404 whose body names one of the endpoint's not-found codes as nil, as it already did for a 400. tranquil PDSes answer a missing record with `404 RecordNotFound`, which surfaced as `.unrecognized(404)`.

## 0.14.0

### Minor Changes

- [#67](https://github.com/germ-network/AtprotoClient/pull/67) [`b183184`](https://github.com/germ-network/AtprotoClient/commit/b1831844e4c0e0773e09e3c2dc801b9a99d6fc71) Thanks [@germ-mark](https://github.com/germ-mark)! - Adopt Swift naming conventions in XRPC query parameters, CID string access, and optional unwrapping. Pin AtprotoTypes to the merged API update and GermConvenience to 0.15.0. See the upstream dependency changesets for the new names and compatibility period.

## 0.13.0

### Minor Changes

- [#65](https://github.com/germ-network/AtprotoClient/pull/65) [`0bc4f56`](https://github.com/germ-network/AtprotoClient/commit/0bc4f563e2c22e92113a9545c921cd232588d610) Thanks [@germ-mark](https://github.com/germ-mark)! - Add `AuthCallable.putRecord(_:validate:swapCommit:swap:)` taking an `Atproto.RecordSwap?`, so a record can be written only if none exists (`.absent` sends `swapRecord: null`) or only over a specific CID. Requires the AtprotoTypes release that adds `RecordSwap`.

## 0.12.0

### Minor Changes

- [#63](https://github.com/germ-network/AtprotoClient/pull/63) [`f236664`](https://github.com/germ-network/AtprotoClient/commit/f23666456176ff2ddc7a50dad36a9a78b1398948) Thanks [@germ-mark](https://github.com/germ-mark)! - Remove the `URLSession` defaults so non-Apple platforms can depend on the fetcher-based API without reaching `URLSession`.

  Breaking: `DidWebResolver.init(fetcher:)`, `DidPlcResolver.init(directory:fetcher:)` and `WellKnownHandleResolver.init(fetcher:)` no longer default to a `URLSession.manualRedirect()`-backed fetcher, and now take an `any RedirectRefusingHTTPFetcher` (from GermConvenience 0.14.0, now required), so a redirect-following fetcher no longer compiles. Pass `ManualRedirectFetcher()` from `GermConvenienceURLSession`, or any conformer of your own. `DnsHandleResolver.init(txtFetcher:)` no longer defaults either; pass a `DNSTXTFetcher`, e.g. `DoHTXTFetcher(fetcher:)`. `StubHTTPFetcher` now conforms to `RedirectRefusingHTTPFetcher`. Also drops the unused `FoundationNetworking` imports from the four resolver files.

## 0.11.1

### Patch Changes

- [#61](https://github.com/germ-network/AtprotoClient/pull/61) [`1408bb1`](https://github.com/germ-network/AtprotoClient/commit/1408bb10cbe68ec83369a29e727d18e486a71b1b) Thanks [@germ-mark](https://github.com/germ-mark)! - `Relationships` now decodes and encodes `blockingByList` under the lexicon's key. It used `blockingbyList`, so the viewer's own list blocks never decoded.

## 0.11.0

### Minor Changes

- [#58](https://github.com/germ-network/AtprotoClient/pull/58) [`18c070d`](https://github.com/germ-network/AtprotoClient/commit/18c070d62897a63f70e74a082365abfbc95dd906) Thanks [@germ-mark](https://github.com/germ-mark)! - Add three Bluesky read helpers on `Atproto.XRPC.BskyAppCallable`: `relationshipLookup(actor:others:)`, which reports which `app.bsky.graph.getRelationships` subjects the AppView returned a relationship for and which it didn't (unlike `getRelationships(actor:subjects:)`, which drops every not-found subject and loses which ones they were) - note that this isn't an account-existence check, since the AppView returns a relationship entry for any well-formed DID whether or not the account exists; and `bskyProfileIfExists(actor:)`, which maps `app.bsky.actor.getProfile`'s undeclared not-found shape (a 400 `InvalidRequest` whose message is "Profile not found") to `nil` rather than throwing. Also add `Atproto.BskyCDN.imageURL(_:did:blob:host:)` to build Bluesky CDN image URLs from a blob reference.

  Also fix `Lexicon.App.Bsky.Graph.GetRelationships.Parameters.init` to accept exactly 30 `others`, matching the lexicon's `others.maxLength: 30` - it previously rejected exactly 30, and make `Lexicon.App.Bsky.Graph.GetRelationships.Errors` (`tooManyOthersInput`, `actorMismatch`) public - it's already thrown by public API.

- [#57](https://github.com/germ-network/AtprotoClient/pull/57) [`f19d608`](https://github.com/germ-network/AtprotoClient/commit/f19d6082269141f7b36d0fe5da0f463db0a8f5d2) Thanks [@germ-mark](https://github.com/germ-mark)! - Add DNS-over-HTTPS TXT and well-known atproto-did handle-resolution components: `Atproto.WellKnownHandleResolver` and `Atproto.DnsHandleResolver`, plus the underlying `Atproto.DNSWireFormat` codec, `Atproto.DNSTXTFetcher` protocol, and `Atproto.DoHTXTFetcher` conformer they're built on. Together these implement the two handle-resolution methods from the atproto handle spec (https://atproto.com/specs/handle) - the DNS TXT method and the HTTPS well-known method - as standalone, portable, `Sendable` components matching `DidWebResolver`/`DidPlcResolver`'s conventions: redirect refusal, response-size bounds, and the resolved value parsed as an `Atproto.DID` (method form checked via `Atproto.DID.init(string:)`).

### Patch Changes

- [#59](https://github.com/germ-network/AtprotoClient/pull/59) [`0706814`](https://github.com/germ-network/AtprotoClient/commit/0706814cd8bc3c2f5100e02f1aafc1ab88ddc7e4) Thanks [@germ-mark](https://github.com/germ-mark)! - Require GermConvenience 0.11.0, whose `URLSession.manualRedirect()` also refuses redirects on Linux and Android. The DID resolvers screen the host once, before the request, so they depend on redirects not being followed.

## 0.10.0

### Minor Changes

- [#55](https://github.com/germ-network/AtprotoClient/pull/55) [`a26d4f2`](https://github.com/germ-network/AtprotoClient/commit/a26d4f27dc2b1601313e0b7a8f5f265b1c84acf5) Thanks [@germ-mark](https://github.com/germ-mark)! - Widen the `swift-crypto` dependency to `from: "5.0.0"`.

  Part of the org-wide move to swift-crypto 5. Builds and the full test suite
  (51 tests) pass against 5.0.0 unchanged.

## 0.9.0

### Minor Changes

- [#49](https://github.com/germ-network/AtprotoClient/pull/49) [`c9d149e`](https://github.com/germ-network/AtprotoClient/commit/c9d149e0655fa959205deefee53366115ba101d3) Thanks [@germ-mark](https://github.com/germ-mark)! - Add `Atproto.DidWebResolver`: resolves a did:web identifier to its DID document by fetching `https://{host}/.well-known/did.json`, matching `@atproto/identity`'s reference resolver (Accept header, redirect refusal, single-segment restriction). Screens the resolved host against a strict hostname allowlist before ever fetching, since a did:web identifier is attacker-influenced input turned directly into a URL (Linear GER-1912) — no port, loopback, or IP-literal host is accepted. Defaults to a redirect-refusing session; fetcher injection is reserved for tests.

### Patch Changes

- [#53](https://github.com/germ-network/AtprotoClient/pull/53) [`5d1ea0a`](https://github.com/germ-network/AtprotoClient/commit/5d1ea0a2df1f64676243fcec339c45bce0efe01e) Thanks [@germ-mark](https://github.com/germ-mark)! - Fix build against GermConvenience 0.8.0, which split `HTTPDataResponse` and
  `HTTPFetcher` out of the base `GermConvenience` library into a new
  `GermConvenienceHTTP` product. Adds the `GermConvenienceHTTP` product
  dependency and the matching import everywhere those types are used, and
  raises the floor to `from: "0.8.0"`.

  No public API change — this only restores buildability against current
  GermConvenience releases.

## 0.8.0

### Minor Changes

- [#46](https://github.com/germ-network/AtprotoClient/pull/46) [`be79b49`](https://github.com/germ-network/AtprotoClient/commit/be79b49fa38e4dc79c4d64b01a29505d24af6c3e) Thanks [@germ-mark](https://github.com/germ-mark)! - Serve `com.atproto.repo.createRecord` from MockPDS. Same guards and body handling as `putRecord`, but the PDS mints the record key — a TID, so the key callers recover from `uri` parses as one. A caller-supplied `rkey` is refused with a 400 rather than honored: without the already-exists failure modeled too, honoring it would just be `putRecord` under another name. Production paths that create records (blocking, for one) were previously untestable against the mock: it 400'd on the way in.

  Fixes the record `uri` the mock reports. Reads returned `at://did:web:example.com/NSID(rawValue: "app.bsky.graph.block")/<rkey>` — a hardcoded authority, and `collection` interpolated as a struct rather than its `rawValue` — and `putRecord` returned the bare placeholder `"example.com"`. Every uri is now built in one place from the repo's own DID, so create, put and read all name the same record the same way.

  Fixes the `cid` that `createRecord` and `putRecord` return: it was the literal `"mock"`, which does not parse as a CID (no `b` prefix, not base32), so feeding it back to anything that takes one failed at the boundary. It is now `Atproto.CID.mock().string`, matching what reads already returned.

  Raises the GermConvenience floor to 0.3.0 and aligns the mock's errors with its cleaned-up handling. The mock's generic 400s said `"Invalid Request"` — with a space, matching no atproto error name — so `parse` fell through and every one reached the caller as an opaque `.unrecognized(400 )`. They are `InvalidRequest` now, which is in `defaultErrors`, so consumers get a typed `.xrpcError` they can match on. `getRecord`'s `catch` moved off `HTTPResponseError.unsuccessfulString`, which 0.3.0 no longer throws, onto the type plus its `code` / `bodyString` accessors.

  Breaking: `MockRepo.init` takes the repo's `did`. Callers that construct a `MockRepo` directly need updating; `MockPDS.host(did:bskyProfile:)` is unchanged. Anything asserting on the old `uri` or `cid` values, or matching a mock 400 as `.unrecognized`, needs updating too.

  The GermConvenience floor is the one to watch downstream: SwiftPM's `from:` is `upToNextMajor` on 0.x, so this drags a consumer's whole graph onto 0.3.0, which is source-breaking for anything that mutates a `BundledHTTPRequest`. oauth4swift ≥ 0.6.0 carries its companion change; first-party mutation sites migrate to `settingHeader(_:for:)`.

## 0.7.0

### Minor Changes

- [#44](https://github.com/germ-network/AtprotoClient/pull/44) [`5a80abf`](https://github.com/germ-network/AtprotoClient/commit/5a80abfee6e76ac48a7bdad32db84028cb072c00) Thanks [@germ-mark](https://github.com/germ-mark)! - Add `unfollow(did:)` to the mock repo and `unfollow(did:from:)` to MockPDS — the inverse of `follow`, removing the matching follow record. Lets tests construct a "not followed" social-graph state (the anchor-route silence-and-relay case). MockAtmosphere parity is added in AtprotoOAuth.

## 0.6.0

### Minor Changes

- [#42](https://github.com/germ-network/AtprotoClient/pull/42) [`c0b6e79`](https://github.com/germ-network/AtprotoClient/commit/c0b6e79f781b6ed7c5ebc429c6cee1cb9d2e8cf4) Thanks [@anna-germ](https://github.com/anna-germ)! - Add `GetProfiles` request and associated data to profile defs

  Thanks @anna (anna@germ.network)!

## 0.5.11

### Patch Changes

- [#40](https://github.com/germ-network/AtprotoClient/pull/40) [`a4d1b9c`](https://github.com/germ-network/AtprotoClient/commit/a4d1b9cafeb4f13ca36ae69df257856db82d8195) Thanks [@germ-mark](https://github.com/germ-mark)! - add mock blocking

## 0.5.10

### Patch Changes

- [#38](https://github.com/germ-network/AtprotoClient/pull/38) [`f7b0726`](https://github.com/germ-network/AtprotoClient/commit/f7b0726f911079306d54ccf758ba27d85b90912c) Thanks [@anna-germ](https://github.com/anna-germ)! - Add getKnownFollowers

## 0.5.9

### Patch Changes

- [#36](https://github.com/germ-network/AtprotoClient/pull/36) [`543dcff`](https://github.com/germ-network/AtprotoClient/commit/543dcffc5fdc07dd39ea980120a5fe637179dd73) Thanks [@germ-mark](https://github.com/germ-mark)! - don't flatten queryItems into a flat array, add subscript accessor for first matching

## 0.5.8

### Patch Changes

- [#33](https://github.com/germ-network/AtprotoClient/pull/33) [`433f819`](https://github.com/germ-network/AtprotoClient/commit/433f819a0256d7c6b54cf3fe9907e7a9ec7f01bf) Thanks [@germ-mark](https://github.com/germ-mark)! - make http requests through GermConvenience, not HTTPTypes, safely wrapping a precondition check in the HTTPResponse init

## 0.5.7

### Patch Changes

- [#31](https://github.com/germ-network/AtprotoClient/pull/31) [`a8447aa`](https://github.com/germ-network/AtprotoClient/commit/a8447aa1eb22266946e3e3df1e3ba477b02977ed) Thanks [@germ-mark](https://github.com/germ-mark)! - bootstrap the mock PDS with a mock bsky profile, fix error with listRecords encoding

## 0.5.6

### Patch Changes

- [#29](https://github.com/germ-network/AtprotoClient/pull/29) [`644597f`](https://github.com/germ-network/AtprotoClient/commit/644597f68cb6139b4e028cc80af26557792d2a6d) Thanks [@germ-mark](https://github.com/germ-mark), [@anna-germ](https://github.com/anna-germ)! - Add Bluesky-specific social graph XRPC calls

## 0.5.5

### Patch Changes

- [#27](https://github.com/germ-network/AtprotoClient/pull/27) [`73a7b06`](https://github.com/germ-network/AtprotoClient/commit/73a7b06881dabb046ce23b6363b971a69c387c81) Thanks [@germ-mark](https://github.com/germ-mark)! - \* Expand ProfileRecordDetailed to include all primitive fields
  - adjust the profile record API's so that we can get an unauth request, and the full auth response object

## 0.5.4

### Patch Changes

- [#25](https://github.com/germ-network/AtprotoClient/pull/25) [`3482ed2`](https://github.com/germ-network/AtprotoClient/commit/3482ed2b582ab04d146bb457dfb1b819cae80d4f) Thanks [@germ-mark](https://github.com/germ-mark)! - We must verify the handle we get back in a DiDDocument

  Following the [AtprotoTypes changes](https://github.com/germ-network/AtprotoTypes/pull/34), we

  - define a shared method to make a call, check for not found error code(s), and return an optional (we use this for `resolveHandle`, but also for `getBlob` and `getRecord`
  - Adjust the `Resolver` interface slightly to return the `Atproto.DiDDocument.Verified` struct instead of a tuple
  - add default implementations to check the resolved DIDDocument for handle validity and did equality

## 0.5.3

### Patch Changes

- [#23](https://github.com/germ-network/AtprotoClient/pull/23) [`068804e`](https://github.com/germ-network/AtprotoClient/commit/068804e891f39175d60d6239570e4d4313348694) Thanks [@germ-mark](https://github.com/germ-mark)! - adopt AtprotoTypes renaming and separate out a mocks target

## 0.5.2

### Patch Changes

- [#21](https://github.com/germ-network/AtprotoClient/pull/21) [`18c1967`](https://github.com/germ-network/AtprotoClient/commit/18c19675cb2ed08a2b85e5cb66e32014842ea3f7) Thanks [@anna-germ](https://github.com/anna-germ)! - Update createdAt record properties to use Atproto.Datetime

## 0.5.1

### Patch Changes

- [#18](https://github.com/germ-network/AtprotoClient/pull/18) [`5d7ad8d`](https://github.com/germ-network/AtprotoClient/commit/5d7ad8d00b68b3d3e9a5d90a647e9517830f3f74) Thanks [@germ-mark](https://github.com/germ-mark)! - add deleteRecord handling, and directly return an error HTTPResponse instead of throwing, catching ,and returning the error response

- [#18](https://github.com/germ-network/AtprotoClient/pull/18) [`7f049c2`](https://github.com/germ-network/AtprotoClient/commit/7f049c211e0150317d53be0ad5f283cfbf300edd) Thanks [@germ-mark](https://github.com/germ-mark)! - implement mock deleteRecord

## 0.5.0

### Minor Changes

- [#15](https://github.com/germ-network/AtprotoClient/pull/15) [`6e21716`](https://github.com/germ-network/AtprotoClient/commit/6e21716e7f15cc5266b6d3c48edb1b4c79219a28) Thanks [@germ-mark](https://github.com/germ-mark)! - Change the PDS to store untyped, encoded records so it can store record types it's not aware of. Validating records is out of scope of this mock. Changes the response API to take an optional authed' DID, which the caller can infer from parsing auth parameters

## 0.4.0

### Minor Changes

- [#14](https://github.com/germ-network/AtprotoClient/pull/14) [`6fe6a0f`](https://github.com/germ-network/AtprotoClient/commit/6fe6a0fabe65ee58609591137b5e40d18764bdef) Thanks [@germ-mark](https://github.com/germ-mark)! - Remove default parameter of URLSession.shared

## 0.3.0

### Minor Changes

- [#12](https://github.com/germ-network/AtprotoClient/pull/12) [`b214d36`](https://github.com/germ-network/AtprotoClient/commit/b214d36420be584a53812fa79cf5a91d502fcc68) Thanks [@germ-mark](https://github.com/germ-mark)! - Build a MockPDS around the AtprotoMockAgent, renamed to MockRepo
  Also constrain the default Agent url construction to enforce that /xrpc/ is the top-level
  path, per the spec

## 0.2.0

### Minor Changes

- [#8](https://github.com/germ-network/AtprotoClient/pull/8) [`cf060e2`](https://github.com/germ-network/AtprotoClient/commit/cf060e286436445d58c0d1ad9308ba3db055d36e) Thanks [@anna-germ](https://github.com/anna-germ)! - Move authed calls from XRPCCallable to XRPCAuthCallable

- [#8](https://github.com/germ-network/AtprotoClient/pull/8) [`6f18fe7`](https://github.com/germ-network/AtprotoClient/commit/6f18fe7e9a5ec5522fd26bd0ef5e68b1bf03c147) Thanks [@anna-germ](https://github.com/anna-germ)! - Refactor protocol names to be in line with Swift API guidance

### Patch Changes

- [#10](https://github.com/germ-network/AtprotoClient/pull/10) [`d7ff2b0`](https://github.com/germ-network/AtprotoClient/commit/d7ff2b07bf603fe0f23c2f1a713eded85dc04ef6) Thanks [@germ-mark](https://github.com/germ-mark)! - Add convenience API's to automatically fill in repo and literal:self rkeys

- [#8](https://github.com/germ-network/AtprotoClient/pull/8) [`a144218`](https://github.com/germ-network/AtprotoClient/commit/a144218f330609b8c5ca231d49ecc0f68b5c72ae) Thanks [@anna-germ](https://github.com/anna-germ)! - Move Bluesky lexicons to AtprotoLexiconBsky

- [#8](https://github.com/germ-network/AtprotoClient/pull/8) [`9868f44`](https://github.com/germ-network/AtprotoClient/commit/9868f44b34e736f004bc0c780bfacf166627724d) Thanks [@anna-germ](https://github.com/anna-germ)! - Create AuthPDSAgent to combine multiple relevant protocols

## 0.1.0

### Minor Changes

- [#3](https://github.com/germ-network/AtprotoClient/pull/3) [`df17b4d`](https://github.com/germ-network/AtprotoClient/commit/df17b4d0298e76d952ea9eb00ced85db1fd01dca) Thanks [@germ-mark](https://github.com/germ-mark)! - Adopt GermConvenience that uses [swift http types](https://github.com/apple/swift-http-types)

  Of note, the new HTTPResponse, unlike URLResponse, no longer contains the request url.

- [#4](https://github.com/germ-network/AtprotoClient/pull/4) [`c71059b`](https://github.com/germ-network/AtprotoClient/commit/c71059b773404e2a506923df6760dc032db9a1c1) Thanks [@germ-mark](https://github.com/germ-mark)! - Based on further consideration of the client, we are able to omit the client (which wraps an agent) and build the API entirely around the Agent

  A type conforming to `AtprotoAgent`

  - is sendable
  - declares a base serviceURL
  - provides a method with the signature of [HTTPFetcher](https://github.com/germ-network/GermConvenience/blob/main/Sources/GermConvenience/HTTPFetcher.swift#L19)

  We first define primitive xrpc request and procedure methods on AtprotoAgent

  We use the primitives to build some basic API's (`getRecord`, `listRecords`, `getBlob`, `putRecord`), as well as a paginated `getFollowsStream` that produces a stream of follows.

  A (expected to be authenticated) agent can declare itself capable of proxying, for which we define additional methods that specify the proxying header.

  We remove the notion of authenticated request. An agent implementation may be authenticated or unauthenticated and adds the authentication on all requests if it is authenticated.

- [#5](https://github.com/germ-network/AtprotoClient/pull/5) [`4332985`](https://github.com/germ-network/AtprotoClient/commit/43329852b35b3cdea446aa2dab5e7437c4a0fb2b) Thanks [@germ-mark](https://github.com/germ-mark)! - narrow xrpc response parsing for
  - the error codes defined in the api spec
  - the error values defined in lexicon
  - the error schema defined for atproto xrpc (https://atproto.com/specs/xrpc#error-responses)
