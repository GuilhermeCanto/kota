import Foundation
import Testing
@testable import Kota

struct KotaISO8601Tests {
    @Test func normalizesMicrosecondsWithoutTimezoneLikeClaudeAPI() {
        let date = KotaISO8601.date(from: "2099-01-01T00:00:00.123456")
        #expect(date != nil)
        #expect(KotaISO8601.string(from: date!) == "2099-01-01T00:00:00.123Z")
    }

    @Test func normalizesSpaceSeparatedUTC() {
        let date = KotaISO8601.date(from: "2099-01-01 00:00:00 UTC")
        #expect(date != nil)
    }
}
