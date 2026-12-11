//
//  DNSSDTXTFetcher.swift
//  AtprotoClientDNSSD
//

#if canImport(dnssd)
	import AtprotoClient
	import AtprotoTypes
	import Foundation
	import dnssd

	extension Atproto {
		/// A `DNSTXTFetcher` that looks names up through the system's DNS service
		/// (`dnssd`).
		///
		/// Queries follow the system's resolver policy - an encrypted DNS profile or
		/// relay, or the process's own fallback resolver - rather than a provider
		/// chosen here. Apple platforms only.
		public struct DNSSDTXTFetcher: DNSTXTFetcher {
			let timeout: Duration
			let query: DNSSDQuery

			/// Creates a fetcher that fails a lookup with `DNSTXTFetcherError.timedOut`
			/// once `timeout` passes without an answer.
			public init(timeout: Duration = .seconds(5)) {
				self.init(timeout: timeout, query: .system)
			}

			init(timeout: Duration, query: DNSSDQuery) {
				self.timeout = timeout
				self.query = query
			}

			/// Returns the TXT records for `name`, empty on NXDOMAIN or NODATA.
			///
			/// An empty result is what the system resolver reports as a negative
			/// answer; it may report the same when its upstream resolver fails.
			///
			/// Throws `DNSTXTFetcherError.timedOut` when `timeout` passes,
			/// `.resolverFailure(code:)` for any other dnssd error, and
			/// `CancellationError` promptly when the calling task is cancelled.
			public func txtRecords(name: String) async throws -> [String] {
				try await DNSSDLookup(name: name, timeout: timeout, query: query)
					.run()
			}
		}
	}
#endif
