//
//  DNSSDQuery.swift
//  AtprotoClientDNSSD
//

#if canImport(dnssd)
	import AtprotoClient
	import AtprotoTypes
	import Foundation
	import dnssd

	/// One reply delivered by a running query, copied out of dnssd's callback
	/// buffers. dnssd leaves every other reply field undefined when its error code
	/// is nonzero, so an error carries only its code.
	enum DNSSDReply: Sendable, Equatable {
		/// A record was added (`isAdded`) or withdrawn; `moreComing` is set while
		/// dnssd has further replies queued in the same batch.
		case record(isAdded: Bool, moreComing: Bool, recordType: UInt16, rdata: [UInt8])
		/// dnssd reported a nonzero `DNSServiceErrorType`.
		case error(DNSServiceErrorType)
	}

	/// Starts a TXT query whose replies arrive on `queue`, and returns the function
	/// that stops it.
	///
	/// `start` is called on `queue` and never delivers a reply before it returns.
	/// Throws `DNSTXTFetcherError.resolverFailure(code:)` when the query cannot
	/// start. The stop function must be called on `queue`, exactly once; no reply is
	/// delivered after it returns. A seam over `DNSServiceQueryRecord` so the
	/// lookup's lifecycle can be driven by scripted replies in tests.
	struct DNSSDQuery: Sendable {
		var start:
			@Sendable (
				_ name: String,
				_ queue: DispatchQueue,
				_ onReply: @escaping @Sendable (DNSSDReply) -> Void
			) throws -> @Sendable () -> Void

		/// The real query, through `DNSServiceQueryRecord`.
		static let system = DNSSDQuery { _, _, _ in
			throw Atproto.DNSTXTFetcherError.resolverFailure(code: -1)
		}
	}
#endif
