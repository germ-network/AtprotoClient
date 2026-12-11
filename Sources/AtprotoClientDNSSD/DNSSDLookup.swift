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
	///
	/// A lookup ends exactly once - by answer, error, deadline or cancellation -
	/// and stops its query on `queue` at that moment.
	final class DNSSDLookup: @unchecked Sendable {
		private enum State {
			case idle
			/// Ended before the caller's continuation was installed.
			case endedEarly(Result<[String], any Error>)
			case running(CheckedContinuation<[String], any Error>)
			case ended
		}

		private let name: String
		private let timeout: Duration
		private let query: DNSSDQuery
		private let queue = DispatchQueue(label: "AtprotoClientDNSSD.lookup")

		private var state = State.idle
		private var stop: (@Sendable () -> Void)?
		private var deadline: (any DispatchSourceTimer)?
		private var records: [String] = []

		init(name: String, timeout: Duration, query: DNSSDQuery) {
			self.name = name
			self.timeout = timeout
			self.query = query
		}

		func run() async throws -> [String] {
			try await withTaskCancellationHandler {
				try await withCheckedThrowingContinuation { continuation in
					queue.async { self.install(continuation) }
				}
			} onCancel: {
				queue.async { self.finish(.failure(CancellationError())) }
			}
		}

		private func install(_ continuation: CheckedContinuation<[String], any Error>) {
			switch state {
			case .endedEarly(let result):
				state = .ended
				continuation.resume(with: result)
			case .idle:
				state = .running(continuation)
				do {
					stop = try query.start(name, queue) { [self] reply in
						handle(reply)
					}
				} catch {
					finish(.failure(error))
					return
				}
				let timer = DispatchSource.makeTimerSource(queue: queue)
				let (seconds, attoseconds) = timeout.components
				timer.schedule(
					deadline: .now() + .seconds(Int(seconds))
						+ .nanoseconds(Int(attoseconds / 1_000_000_000)))
				timer.setEventHandler { [self] in
					finish(.failure(Atproto.DNSTXTFetcherError.timedOut))
				}
				timer.resume()
				deadline = timer
			case .running, .ended:
				preconditionFailure("a lookup is installed once")
			}
		}

		private func handle(_ reply: DNSSDReply) {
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
			switch state {
			case .idle:
				state = .endedEarly(result)
			case .running(let continuation):
				state = .ended
				deadline?.cancel()
				deadline = nil
				stop?()
				stop = nil
				continuation.resume(with: result)
			case .endedEarly, .ended:
				break
			}
		}
	}
#endif
