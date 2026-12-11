//
//  DNSSDTXTFetcherTests.swift
//  AtprotoClientDNSSDTests
//

#if canImport(dnssd)
	import AtprotoClient
	import AtprotoTypes
	import Foundation
	import Testing
	import dnssd

	@testable import AtprotoClientDNSSD

	private let txtType = UInt16(kDNSServiceType_TXT)
	private let cnameType = UInt16(kDNSServiceType_CNAME)

	private func txtRdata(_ text: String) -> [UInt8] {
		[UInt8(text.utf8.count)] + Array(text.utf8)
	}

	private func txt(_ text: String, added: Bool = true, moreComing: Bool = false)
		-> DNSSDReply
	{
		.record(
			isAdded: added, moreComing: moreComing, recordType: txtType,
			rdata: txtRdata(text))
	}

	private func code(_ value: Int) -> DNSServiceErrorType {
		DNSServiceErrorType(value)
	}

	/// A `DNSSDQuery` that plays a script of replies on the lookup's queue once
	/// `start` has returned, as dnssd does, and counts starts and stops.
	/// `repliesAfterStop` deliberately breaks the query contract by replying after
	/// the stop, to exercise a lookup's guard against ending twice.
	private final class ScriptedQuery: @unchecked Sendable {
		private let lock = NSLock()
		private var _starts = 0
		private var _stops = 0
		private var _queue: DispatchQueue?

		let script: [DNSSDReply]
		let startError: (any Error)?
		let repliesAfterStop: [DNSSDReply]
		let scriptDelay: DispatchTimeInterval

		init(
			_ script: [DNSSDReply] = [],
			repliesAfterStop: [DNSSDReply] = [],
			scriptDelay: DispatchTimeInterval = .seconds(0),
			startError: (any Error)? = nil
		) {
			self.script = script
			self.repliesAfterStop = repliesAfterStop
			self.scriptDelay = scriptDelay
			self.startError = startError
		}

		var starts: Int { lock.withLock { _starts } }
		var stops: Int { lock.withLock { _stops } }

		var query: DNSSDQuery {
			DNSSDQuery { [self] _, queue, onReply in
				if let startError { throw startError }
				lock.withLock {
					_starts += 1
					_queue = queue
				}
				queue.asyncAfter(deadline: .now() + self.scriptDelay) {
					for reply in self.script { onReply(reply) }
				}
				return { [self] in
					dispatchPrecondition(condition: .onQueue(queue))
					lock.withLock { _stops += 1 }
					queue.async {
						for reply in self.repliesAfterStop {
							onReply(reply)
						}
					}
				}
			}
		}

		/// Returns once everything already queued on the lookup's queue has run.
		func drain() {
			lock.withLock { _queue }?.sync {}
		}

		struct StartTimeout: Error {}

		func waitUntilStarted() async throws {
			let deadline = ContinuousClock.now + .seconds(2)
			while starts == 0 {
				guard ContinuousClock.now < deadline else {
					throw StartTimeout()
				}
				try await Task.sleep(for: .milliseconds(1))
			}
		}

		func fetcher(timeout: Duration = .seconds(30)) -> Atproto.DNSSDTXTFetcher {
			.init(timeout: timeout, query: query)
		}
	}

	/// Replies are scripted through `DNSSDQuery`, so every outcome of a lookup can
	/// be forced without the network.
	struct DNSSDTXTFetcherReplyTests {
		private func lookup(_ script: [DNSSDReply]) async throws -> [String] {
			try await ScriptedQuery(script).fetcher()
				.txtRecords(name: "_atproto.example.com")
		}

		@Test func returnsEveryTXTRecordOnceTheBatchCompletes() async throws {
			let records = try await lookup([
				txt("did=did:plc:a", moreComing: true), txt("did=did:plc:b"),
			])
			#expect(records == ["did=did:plc:a", "did=did:plc:b"])
		}

		/// CNAME intermediates arrive as a batch with no TXT answer in it; that
		/// batch is not the answer.
		@Test func waitsPastABatchWithNoTXTAnswer() async throws {
			let cname = DNSSDReply.record(
				isAdded: true, moreComing: false, recordType: cnameType,
				rdata: [1, 2])
			let records = try await lookup([cname, txt("did=did:plc:a")])
			#expect(records == ["did=did:plc:a"])
		}

		/// A reply without `kDNSServiceFlagsAdd` withdraws a record; it is never
		/// returned as an answer.
		@Test func ignoresRecordRemovals() async throws {
			let records = try await lookup([
				txt("did=did:plc:old", added: false, moreComing: true),
				txt("did=did:plc:a"),
			])
			#expect(records == ["did=did:plc:a"])
		}

		/// Withdrawing a record is still a reply in the batch: a batch that ends on
		/// a removal ends the lookup like any other.
		@Test func aBatchEndingOnARemovalStillEndsTheLookup() async throws {
			let records = try await lookup([
				txt("did=did:plc:a", moreComing: true),
				txt("did=did:plc:old", added: false),
				txt("did=did:plc:late"),
			])
			#expect(records == ["did=did:plc:a"])
		}

		/// A TXT reply with no rdata carries no character-string; it is skipped,
		/// not returned as an empty record.
		@Test func skipsATXTReplyWithNoRdata() async throws {
			let empty = DNSSDReply.record(
				isAdded: true, moreComing: true, recordType: txtType, rdata: [])
			let records = try await lookup([empty, txt("did=did:plc:a")])
			#expect(records == ["did=did:plc:a"])
		}

		/// A negative reply ends the lookup with whatever TXT records were already
		/// collected - normally none.
		@Test func aNegativeReplyKeepsRecordsAlreadyCollected() async throws {
			let records = try await lookup([
				txt("did=did:plc:a", moreComing: true),
				.error(code(kDNSServiceErr_NoSuchRecord)),
			])
			#expect(records == ["did=did:plc:a"])
		}

		@Test func noSuchNameIsAnEmptyAnswer() async throws {
			let records = try await lookup([.error(code(kDNSServiceErr_NoSuchName))])
			#expect(records == [])
		}

		@Test func noSuchRecordIsAnEmptyAnswer() async throws {
			let records = try await lookup([.error(code(kDNSServiceErr_NoSuchRecord))])
			#expect(records == [])
		}

		/// A resolver timeout is a failure the caller must be able to tell apart
		/// from "no record".
		@Test func dnssdTimeoutThrowsTimedOutNotAnEmptyAnswer() async throws {
			await #expect(throws: Atproto.DNSTXTFetcherError.timedOut) {
				try await lookup([.error(code(kDNSServiceErr_Timeout))])
			}
		}

		@Test func otherDNSSDErrorsThrowResolverFailureWithTheirCode() async throws {
			let failure = code(kDNSServiceErr_ServiceNotRunning)
			await #expect(
				throws: Atproto.DNSTXTFetcherError.resolverFailure(code: failure)
			) {
				try await lookup([.error(failure)])
			}
		}

		@Test func aQueryThatFailsToStartThrowsResolverFailure() async throws {
			let failure = Atproto.DNSTXTFetcherError.resolverFailure(code: 42)
			let fake = ScriptedQuery(startError: failure)
			await #expect(throws: failure) {
				try await fake.fetcher().txtRecords(name: "_atproto.example.com")
			}
		}
	}

	/// The decode of dnssd's raw callback values into a `DNSSDReply`.
	struct DNSSDReplyDecodeTests {
		private let noError = DNSServiceErrorType(kDNSServiceErr_NoError)
		private let add = DNSServiceFlags(kDNSServiceFlagsAdd)
		private let moreComing = DNSServiceFlags(kDNSServiceFlagsMoreComing)

		private func decode(
			flags: DNSServiceFlags, errorCode: DNSServiceErrorType? = nil,
			rdata: [UInt8]? = txtRdata("did=did:plc:a"), rdataLength: UInt16? = nil
		) -> DNSSDReply {
			let code = errorCode ?? noError
			guard let rdata else {
				return DNSSDReply(
					flags: flags, errorCode: code, recordType: txtType,
					rdataLength: rdataLength ?? 0, rdata: nil)
			}
			return rdata.withUnsafeBytes {
				DNSSDReply(
					flags: flags, errorCode: code, recordType: txtType,
					rdataLength: rdataLength ?? UInt16(rdata.count),
					rdata: $0.baseAddress)
			}
		}

		@Test(arguments: [false, true])
		func moreComingFollowsItsFlag(set: Bool) {
			let reply = decode(flags: add | (set ? moreComing : 0))
			guard case .record(_, let decoded, _, _) = reply else {
				Issue.record("expected a record, got \(reply)")
				return
			}
			#expect(decoded == set)
		}

		@Test(arguments: [false, true])
		func isAddedFollowsItsFlag(set: Bool) {
			let reply = decode(flags: set ? add : 0)
			guard case .record(let decoded, _, _, _) = reply else {
				Issue.record("expected a record, got \(reply)")
				return
			}
			#expect(decoded == set)
		}

		@Test func theRecordCarriesItsTypeAndRdata() {
			#expect(
				decode(flags: add)
					== .record(
						isAdded: true, moreComing: false,
						recordType: txtType,
						rdata: txtRdata("did=did:plc:a")))
		}

		@Test func theRecordTypeIsPassedThrough() {
			let reply = [UInt8]([1, 2]).withUnsafeBytes {
				DNSSDReply(
					flags: add, errorCode: noError, recordType: cnameType,
					rdataLength: 2, rdata: $0.baseAddress)
			}
			#expect(
				reply
					== .record(
						isAdded: true, moreComing: false,
						recordType: cnameType,
						rdata: [1, 2]))
		}

		/// dnssd leaves flags, type and rdata undefined on an error, so a nonzero
		/// code wins over whatever else the callback was handed.
		@Test func aNonzeroErrorCodeIsAnErrorWithoutReadingTheRest() {
			let failure = DNSServiceErrorType(kDNSServiceErr_NoSuchName)
			let reply = DNSSDReply(
				flags: add | moreComing, errorCode: failure, recordType: txtType,
				rdataLength: 1000,
				rdata: UnsafeRawPointer(bitPattern: 0x10))
			#expect(reply == .error(failure))
		}

		@Test func aMissingRdataPointerIsEmptyRdata() {
			let reply = decode(flags: add, rdata: nil, rdataLength: 5)
			#expect(
				reply
					== .record(
						isAdded: true, moreComing: false,
						recordType: txtType, rdata: []
					))
		}

		@Test func aZeroRdataLengthIsEmptyRdata() {
			let reply = decode(flags: add, rdataLength: 0)
			#expect(
				reply
					== .record(
						isAdded: true, moreComing: false,
						recordType: txtType, rdata: []
					))
		}
	}

	@Suite(.timeLimit(.minutes(1)))
	struct DNSSDTXTFetcherLifecycleTests {
		private let name = "_atproto.example.com"

		/// A silent resolver ends at our deadline with `.timedOut`, never `[]`.
		@Test func hittingTheDeadlineThrowsTimedOut() async throws {
			let fake = ScriptedQuery()
			await #expect(throws: Atproto.DNSTXTFetcherError.timedOut) {
				try await fake.fetcher(timeout: .milliseconds(100)).txtRecords(
					name: name)
			}
		}

		/// A caller cancelled mid-query gets `CancellationError` well before the
		/// deadline, not after it.
		@Test func cancellingARunningQueryThrowsCancellationErrorPromptly() async throws {
			let fake = ScriptedQuery()
			let fetcher = fake.fetcher(timeout: .seconds(30))
			let task = Task { try await fetcher.txtRecords(name: name) }
			try await fake.waitUntilStarted()

			let start = ContinuousClock.now
			task.cancel()
			await #expect(throws: CancellationError.self) { try await task.value }
			#expect(ContinuousClock.now - start < .seconds(1))
		}

		/// Cancellation that lands before the query is installed must still end the
		/// lookup, without starting a query. The task cancels itself before calling,
		/// so the ordering is deterministic.
		@Test func cancellingBeforeTheQueryStartsNeverStartsIt() async throws {
			let fake = ScriptedQuery([txt("did=did:plc:a")])
			let fetcher = fake.fetcher()
			let task = Task {
				withUnsafeCurrentTask { $0?.cancel() }
				return try await fetcher.txtRecords(name: name)
			}

			await #expect(throws: CancellationError.self) { try await task.value }
			#expect(fake.starts == 0)
			#expect(fake.stops == 0)
		}

		enum Ending: CaseIterable {
			case answer, error, deadline, cancellation
		}

		/// Whatever ends a lookup - an answer, an error, the deadline or
		/// cancellation - the query is stopped exactly once, on its own queue.
		@Test(arguments: Ending.allCases)
		func everyEndingStopsTheQueryOnceOnItsQueue(ending: Ending) async throws {
			let fake: ScriptedQuery
			let timeout: Duration
			switch ending {
			case .answer:
				fake = ScriptedQuery([txt("did=did:plc:a")])
				timeout = .seconds(30)
			case .error:
				fake = ScriptedQuery([
					.error(code(kDNSServiceErr_ServiceNotRunning))
				])
				timeout = .seconds(30)
			case .deadline:
				fake = ScriptedQuery()
				timeout = .milliseconds(50)
			case .cancellation:
				fake = ScriptedQuery()
				timeout = .seconds(30)
			}
			let fetcher = fake.fetcher(timeout: timeout)
			let task = Task { try await fetcher.txtRecords(name: name) }
			if ending == .cancellation {
				try await fake.waitUntilStarted()
				task.cancel()
			}

			_ = try? await task.value

			#expect(fake.starts == 1)
			#expect(fake.stops == 1)
			fake.drain()
			#expect(fake.stops == 1)
		}

		/// The deadline keeps its sub-second part: an answer at 50 ms beats a
		/// 500 ms deadline.
		@Test func aDeadlineKeepsItsFractionOfASecond() async throws {
			let fake = ScriptedQuery(
				[txt("did=did:plc:a")], scriptDelay: .milliseconds(50))

			let records = try await fake.fetcher(timeout: .milliseconds(500))
				.txtRecords(name: name)

			#expect(records == ["did=did:plc:a"])
		}

		/// A finished lookup keeps nothing alive: its deadline timer is cancelled, so
		/// the lookup is released as soon as it ends rather than at the deadline.
		@Test(arguments: [false, true])
		func aFinishedLookupIsReleased(cancelled: Bool) async throws {
			let fake = ScriptedQuery(cancelled ? [] : [txt("did=did:plc:a")])
			weak var weakLookup: DNSSDLookup?
			do {
				let lookup = DNSSDLookup(
					name: name, timeout: .seconds(30), query: fake.query)
				weakLookup = lookup
				let task = Task { try await lookup.run() }
				if cancelled {
					try await fake.waitUntilStarted()
					task.cancel()
				}
				_ = try? await task.value
			}

			fake.drain()
			// The caller can resume before the lookup's queue drops its last
			// reference, so allow a moment; a kept timer holds it for the
			// full 30 s deadline.
			let giveUp = ContinuousClock.now + .seconds(2)
			while weakLookup != nil, ContinuousClock.now < giveUp {
				try await Task.sleep(for: .milliseconds(10))
			}
			#expect(weakLookup == nil)
		}

		/// A reply racing the end of a lookup neither resumes the caller twice nor
		/// replaces the result already returned.
		@Test func aReplyAfterTheLookupEndsIsIgnored() async throws {
			let fake = ScriptedQuery(
				[txt("did=did:plc:a")],
				repliesAfterStop: [
					.error(code(kDNSServiceErr_ServiceNotRunning)),
					txt("did=did:plc:late"),
				])

			let records = try await fake.fetcher().txtRecords(name: name)
			fake.drain()

			#expect(records == ["did=did:plc:a"])
			#expect(fake.stops == 1)
		}
	}

	/// Against the real system resolver.
	struct DNSSDTXTFetcherSystemTests {
		private final class Token: Sendable {}

		private func nonexistentName() -> String { "_atproto.\(UUID().uuidString).invalid" }

		@Test func aNonexistentNameIsAnEmptyAnswer() async throws {
			let records = try await Atproto.DNSSDTXTFetcher()
				.txtRecords(name: nonexistentName())
			#expect(records == [])
		}

		/// dnssd rejects a malformed name when the query starts; the failure is
		/// reported with dnssd's code and the query's resources are released.
		@Test func aMalformedNameThrowsResolverFailure() async throws {
			await #expect(
				throws: Atproto.DNSTXTFetcherError.resolverFailure(
					code: DNSServiceErrorType(kDNSServiceErr_BadParam))
			) {
				try await Atproto.DNSSDTXTFetcher().txtRecords(name: "a..b")
			}
		}

		/// Lookups cancelled at varying points while live each end exactly once and
		/// stop their dnssd query outside its callback without crashing.
		@Test func cancellingLiveLookupsMidFlightEndsEachOnce() async throws {
			let fetcher = Atproto.DNSSDTXTFetcher()
			// Names under a real zone go upstream, so the queries are still in flight
			// when cancelled.
			let names = (0..<50).map { _ in "_atproto.\(UUID().uuidString).example.com"
			}

			let outcomes = await withTaskGroup(of: String.self) { group in
				for (index, name) in names.enumerated() {
					group.addTask {
						let lookup = Task {
							try await fetcher.txtRecords(name: name)
						}
						try? await Task.sleep(
							for: .milliseconds(index % 21))
						lookup.cancel()
						do {
							return try await lookup.value.isEmpty
								? "empty" : "records"
						} catch is CancellationError {
							return "cancelled"
						} catch {
							return "\(error)"
						}
					}
				}
				return await group.reduce(into: []) { $0.append($1) }
			}

			// What an uncancelled lookup answers depends on the host's resolver
			// (simulators on CI report failures for these names), so only the
			// ending itself is pinned: every lookup returns, none crashes.
			#expect(outcomes.count == names.count, "\(outcomes)")
			#expect(outcomes.contains("cancelled"), "\(outcomes)")
			#expect(!outcomes.contains("records"), "\(outcomes)")
		}

		@Test func findsTheTXTRecordOfAKnownHandle() async throws {
			let records = try await Atproto.DNSSDTXTFetcher()
				.txtRecords(name: "_atproto.bsky.app")
			#expect(records.contains { $0.hasPrefix("did=did:plc:") })
		}

		/// The system query holds its reply handler only while running: once
		/// stopped, nothing it captured stays alive.
		@Test func aStoppedSystemQueryReleasesItsReplyHandler() async throws {
			let queue = DispatchQueue(label: "test.system-query")
			weak var weakToken: Token?
			let stop: @Sendable () -> Void
			do {
				let token = Token()
				weakToken = token
				stop = try queue.sync {
					try DNSSDQuery.system.start(nonexistentName(), queue) { _ in
						_ = token
					}
				}
			}
			#expect(weakToken != nil)

			queue.sync { stop() }

			#expect(weakToken == nil)
		}

		/// A system query that fails to start keeps nothing it was given alive.
		@Test func aSystemQueryThatFailsToStartReleasesItsReplyHandler() async throws {
			let queue = DispatchQueue(label: "test.system-query")
			weak var weakToken: Token?
			do {
				let token = Token()
				weakToken = token
				#expect(throws: Atproto.DNSTXTFetcherError.self) {
					try queue.sync {
						try DNSSDQuery.system.start("a..b", queue) { _ in
							_ = token
						}
					}
				}
			}

			#expect(weakToken == nil)
		}
	}
#endif
