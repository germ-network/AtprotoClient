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
		///
		/// Asks for intermediates so an authoritative negative answer is reported
		/// rather than left to the caller's deadline. No dnssd timeout flag is set:
		/// the lookup's own deadline governs.
		static let system = DNSSDQuery { name, queue, onReply in
			let context = Unmanaged.passRetained(ReplyContext(onReply))
			var ref: DNSServiceRef?
			let startError = DNSServiceQueryRecord(
				&ref, DNSServiceFlags(kDNSServiceFlagsReturnIntermediates), 0, name,
				UInt16(kDNSServiceType_TXT), UInt16(kDNSServiceClass_IN),
				systemReply,
				context.toOpaque())
			guard startError == DNSServiceErrorType(kDNSServiceErr_NoError), let ref
			else {
				context.release()
				throw Atproto.DNSTXTFetcherError.resolverFailure(
					code: startError
						== DNSServiceErrorType(kDNSServiceErr_NoError)
						? DNSServiceErrorType(kDNSServiceErr_Unknown)
						: startError)
			}

			let queueError = DNSServiceSetDispatchQueue(ref, queue)
			guard queueError == DNSServiceErrorType(kDNSServiceErr_NoError) else {
				DNSServiceRefDeallocate(ref)
				context.release()
				throw Atproto.DNSTXTFetcherError.resolverFailure(code: queueError)
			}

			let running = RunningQuery(ref: ref, context: context)
			return {
				dispatchPrecondition(condition: .onQueue(queue))
				running.stop()
			}
		}
	}

	/// What dnssd's C callback hands replies to; kept alive by one retain that
	/// is balanced when the query stops or fails to start.
	private final class ReplyContext: Sendable {
		let onReply: @Sendable (DNSSDReply) -> Void

		init(_ onReply: @escaping @Sendable (DNSSDReply) -> Void) {
			self.onReply = onReply
		}
	}

	/// A started query's `DNSServiceRef` and the retained context passed with it.
	/// Touched only on the query's queue.
	private final class RunningQuery: @unchecked Sendable {
		private var ref: DNSServiceRef?
		private var context: Unmanaged<ReplyContext>?

		init(ref: DNSServiceRef, context: Unmanaged<ReplyContext>) {
			self.ref = ref
			self.context = context
		}

		func stop() {
			guard let ref else { return }
			DNSServiceRefDeallocate(ref)
			context?.release()
			self.ref = nil
			context = nil
		}
	}

	private let systemReply: DNSServiceQueryRecordReply = {
		_, flags, _, errorCode, _, recordType, _, rdataLength, rdata, _, context in
		guard let context else { return }
		let reply = Unmanaged<ReplyContext>.fromOpaque(context).takeUnretainedValue()
		guard errorCode == DNSServiceErrorType(kDNSServiceErr_NoError) else {
			reply.onReply(.error(errorCode))
			return
		}
		let bytes =
			if let rdata, rdataLength > 0 {
				Array(
					UnsafeBufferPointer(
						start: rdata.assumingMemoryBound(to: UInt8.self),
						count: Int(rdataLength)))
			} else {
				[UInt8]()
			}
		reply.onReply(
			.record(
				isAdded: flags & DNSServiceFlags(kDNSServiceFlagsAdd) != 0,
				moreComing: flags & DNSServiceFlags(kDNSServiceFlagsMoreComing)
					!= 0,
				recordType: recordType, rdata: bytes))
	}
#endif
