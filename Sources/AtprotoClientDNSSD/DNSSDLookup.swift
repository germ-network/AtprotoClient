//
//  DNSSDLookup.swift
//  AtprotoClientDNSSD
//

#if canImport(dnssd)
	import AtprotoClient
	import AtprotoTypes
	import Foundation
	import dnssd

	/// One TXT lookup. All state lives on `queue`, which is also the queue the
	/// query delivers its replies on, so no lock is needed.
	final class DNSSDLookup: @unchecked Sendable {
		private let name: String
		private let query: DNSSDQuery
		private let queue = DispatchQueue(label: "AtprotoClientDNSSD.lookup")

		private var continuation: CheckedContinuation<[String], any Error>?
		private var stop: (@Sendable () -> Void)?
		private var records: [String] = []

		init(name: String, query: DNSSDQuery) {
			self.name = name
			self.query = query
		}

		func run() async throws -> [String] {
			try await withCheckedThrowingContinuation { continuation in
				queue.async { self.install(continuation) }
			}
		}

		private func install(_ continuation: CheckedContinuation<[String], any Error>) {
			self.continuation = continuation
			do {
				stop = try query.start(name, queue) { [self] reply in
					handle(reply)
				}
			} catch {
				finish(.failure(error))
			}
		}

		private func handle(_ reply: DNSSDReply) {
			guard continuation != nil else { return }
			switch reply {
			case .error(let code):
				switch Int(code) {
				case kDNSServiceErr_NoSuchName, kDNSServiceErr_NoSuchRecord:
					finish(.success(records))
				case kDNSServiceErr_Timeout:
					finish(.failure(Atproto.DNSTXTFetcherError.timedOut))
				default:
					finish(
						.failure(
							Atproto.DNSTXTFetcherError.resolverFailure(
								code: code)))
				}
			case .record(let isAdded, let moreComing, let recordType, let rdata):
				if isAdded, recordType == UInt16(kDNSServiceType_TXT),
					!rdata.isEmpty
				{
					records.append(
						Atproto.DNSWireFormat.joinedCharacterStrings(
							rdata[...]))
				}
				if !moreComing, !records.isEmpty {
					finish(.success(records))
				}
			}
		}

		private func finish(_ result: Result<[String], any Error>) {
			guard let continuation else { return }
			self.continuation = nil
			stop?()
			stop = nil
			continuation.resume(with: result)
		}
	}
#endif
