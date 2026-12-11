---
"@germ-network/atprotoclient": minor
---

Add the `AtprotoClientDNSSD` product with `Atproto.DNSSDTXTFetcher`, a `DNSTXTFetcher` that resolves through the system's DNS service on Apple platforms, with a per-lookup deadline and prompt cancellation. `Atproto.DoHTXTFetcher` gains an initializer that reads its providers from a closure at the start of every query. `init(fetcher:serverURLs:timeout:)` and `defaultProviders` are deprecated in its favour: a fixed Cloudflare-first list can't follow a provider becoming unreachable.
