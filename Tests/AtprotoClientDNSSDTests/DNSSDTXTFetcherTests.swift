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

	/// Replies are scripted through `DNSSDQuery`, so every outcome of a lookup can
	/// be forced without the network.
	struct DNSSDTXTFetcherReplyTests {
		@Test func returnsEveryTXTRecordOnceTheBatchCompletes() async throws {
			Issue.record("pending")
		}

		/// CNAME intermediates arrive as a batch with no TXT answer in it; that
		/// batch is not the answer.
		@Test func waitsPastABatchWithNoTXTAnswer() async throws {
			Issue.record("pending")
		}

		/// A reply without `kDNSServiceFlagsAdd` withdraws a record; it is never
		/// returned as an answer.
		@Test func ignoresRecordRemovals() async throws {
			Issue.record("pending")
		}

		/// Withdrawing a record is still a reply in the batch: a batch that ends on
		/// a removal ends the lookup like any other.
		@Test func aBatchEndingOnARemovalStillEndsTheLookup() async throws {
			Issue.record("pending")
		}

		/// A TXT reply with no rdata carries no character-string; it is skipped,
		/// not returned as an empty record.
		@Test func skipsATXTReplyWithNoRdata() async throws {
			Issue.record("pending")
		}

		/// A negative reply ends the lookup with whatever TXT records were already
		/// collected - normally none.
		@Test func aNegativeReplyKeepsRecordsAlreadyCollected() async throws {
			Issue.record("pending")
		}

		@Test func noSuchNameIsAnEmptyAnswer() async throws {
			Issue.record("pending")
		}

		@Test func noSuchRecordIsAnEmptyAnswer() async throws {
			Issue.record("pending")
		}

		/// A resolver timeout is a failure the caller must be able to tell apart
		/// from "no record".
		@Test func dnssdTimeoutThrowsTimedOutNotAnEmptyAnswer() async throws {
			Issue.record("pending")
		}

		@Test func otherDNSSDErrorsThrowResolverFailureWithTheirCode() async throws {
			Issue.record("pending")
		}

		@Test func aQueryThatFailsToStartThrowsResolverFailure() async throws {
			Issue.record("pending")
		}
	}

	struct DNSSDTXTFetcherLifecycleTests {
		/// A silent resolver ends at our deadline with `.timedOut`, never `[]`.
		@Test func hittingTheDeadlineThrowsTimedOut() async throws {
			Issue.record("pending")
		}

		/// A caller cancelled mid-query gets `CancellationError` well before the
		/// deadline, not after it.
		@Test func cancellingARunningQueryThrowsCancellationErrorPromptly() async throws {
			Issue.record("pending")
		}

		/// Cancellation that lands before the query is installed must still end the
		/// lookup, without starting a query. The task cancels itself before calling,
		/// so the ordering is deterministic.
		@Test func cancellingBeforeTheQueryStartsNeverStartsIt() async throws {
			Issue.record("pending")
		}

		/// Whatever ends a lookup - an answer, an error, the deadline or
		/// cancellation - the query is stopped exactly once, on its own queue.
		@Test func everyEndingStopsTheQueryOnceOnItsQueue() async throws {
			Issue.record("pending")
		}

		/// A reply racing the end of a lookup neither resumes the caller twice nor
		/// replaces the result already returned.
		@Test func aReplyAfterTheLookupEndsIsIgnored() async throws {
			Issue.record("pending")
		}
	}

	/// Against the real system resolver.
	struct DNSSDTXTFetcherSystemTests {
		@Test func aNonexistentNameIsAnEmptyAnswer() async throws {
			Issue.record("pending")
		}

		/// dnssd rejects a malformed name when the query starts; the failure is
		/// reported with dnssd's code and the query's resources are released.
		@Test func aMalformedNameThrowsResolverFailure() async throws {
			Issue.record("pending")
		}

		/// Lookups cancelled at varying points while live each end exactly once,
		/// with `CancellationError` or their answer, and stop their dnssd query
		/// outside its callback without crashing.
		@Test func cancellingLiveLookupsMidFlightEndsEachOnce() async throws {
			Issue.record("pending")
		}

		@Test func findsTheTXTRecordOfAKnownHandle() async throws {
			Issue.record("pending")
		}

		/// The system query holds its reply handler only while running: once
		/// stopped, nothing it captured stays alive.
		@Test func aStoppedSystemQueryReleasesItsReplyHandler() async throws {
			Issue.record("pending")
		}

		/// A system query that fails to start keeps nothing it was given alive.
		@Test func aSystemQueryThatFailsToStartReleasesItsReplyHandler() async throws {
			Issue.record("pending")
		}
	}
#endif
