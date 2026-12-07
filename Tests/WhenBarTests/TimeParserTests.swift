import Foundation
import WhenBarCore

@main
struct WhenBarSelfTest {
    static let sgt = TimeZone(identifier: "Asia/Singapore")!

    static func makeDate(year: Int, month: Int, day: Int, hour: Int, minute: Int = 0, tz: TimeZone) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        return cal.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    static func expectEqual<T: Equatable>(_ actual: T, _ expected: T, _ label: String, failures: inout [String]) {
        if actual != expected {
            failures.append("FAIL [\(label)]: expected '\(expected)', got '\(actual)'")
        }
    }

    static func main() {
        var failures: [String] = []
        var passed = 0

        func run(_ name: String, _ block: () -> Void) {
            let before = failures.count
            block()
            if failures.count == before {
                passed += 1
                print("  PASS  \(name)")
            } else {
                print("  FAIL  \(name)")
            }
        }

        let dec7 = makeDate(year: 2026, month: 12, day: 7, hour: 12, tz: sgt) // Mon Dec 7, 2026
        let jul15 = makeDate(year: 2026, month: 7, day: 15, hour: 12, tz: sgt) // Wed Jul 15, 2026

        run("Basic NZ to Singapore conversion during NZDT (Dec)") {
            guard let parsed = TimeParser.parse("3pm nz", referenceDate: dec7, localTimeZone: sgt) else {
                failures.append("parse returned nil"); return
            }
            expectEqual(parsed.sourceCity.identifier, "Pacific/Auckland", "source", failures: &failures)
            expectEqual(parsed.targetCity.identifier, "Asia/Singapore", "target", failures: &failures)
            expectEqual(TimeFormatterHelper.formatTime(parsed.startDate, in: sgt), "10:00 AM", "sgt time", failures: &failures)
            expectEqual(TimeFormatterHelper.formatTime(parsed.startDate, in: parsed.sourceCity.timeZone), "3:00 PM", "nz time", failures: &failures)
            expectEqual(parsed.dstNotice == nil, true, "no dst notice", failures: &failures)
        }

        run("Typing NZST during NZDT auto-adjusts to Auckland local time + friendly notice") {
            guard let parsed = TimeParser.parse("3pm nzst", referenceDate: dec7, localTimeZone: sgt) else {
                failures.append("parse returned nil"); return
            }
            expectEqual(TimeFormatterHelper.formatTime(parsed.startDate, in: sgt), "10:00 AM", "auto-adjusted sgt", failures: &failures)
            guard let notice = parsed.dstNotice else {
                failures.append("expected dstNotice"); return
            }
            expectEqual(notice.typedAbbreviation, "NZST", "typed abbr", failures: &failures)
            expectEqual(notice.activeAbbreviation, "NZDT", "active abbr", failures: &failures)
            expectEqual(TimeFormatterHelper.formatTime(notice.literalDate, in: sgt), "11:00 AM", "literal fallback", failures: &failures)
        }

        run("Typing PST during July (US summer) auto-adjusts to PDT") {
            guard let parsed = TimeParser.parse("9am pst", referenceDate: jul15, localTimeZone: sgt) else {
                failures.append("parse returned nil"); return
            }
            expectEqual(TimeFormatterHelper.formatTime(parsed.startDate, in: sgt), "12:00 AM", "auto-adjusted sgt", failures: &failures)
            expectEqual(TimeFormatterHelper.dayDelta(for: parsed.startDate, in: sgt, comparedTo: parsed.sourceCity.timeZone), 1, "next day", failures: &failures)
            guard let notice = parsed.dstNotice else {
                failures.append("expected dstNotice"); return
            }
            expectEqual(notice.typedAbbreviation, "PST", "typed", failures: &failures)
            expectEqual(notice.activeAbbreviation, "PDT", "active", failures: &failures)
            expectEqual(TimeFormatterHelper.formatTime(notice.literalDate, in: sgt), "1:00 AM", "literal", failures: &failures)
        }

        run("Messy email paste: 'Thursday at 3:30 PM NZDT'") {
            guard let parsed = TimeParser.parse("Thursday at 3:30 PM NZDT", referenceDate: dec7, localTimeZone: sgt) else {
                failures.append("parse returned nil"); return
            }
            expectEqual(parsed.sourceCity.identifier, "Pacific/Auckland", "source", failures: &failures)
            expectEqual(TimeFormatterHelper.formatTime(parsed.startDate, in: sgt), "10:30 AM", "time", failures: &failures)
            expectEqual(TimeFormatterHelper.formatShortDate(parsed.startDate, in: sgt), "Thu, Dec 10", "date", failures: &failures)
        }

        run("Time range: '2-3:30pm nz'") {
            guard let parsed = TimeParser.parse("2-3:30pm nz", referenceDate: dec7, localTimeZone: sgt),
                  let end = parsed.endDate else {
                failures.append("parse returned nil or no end"); return
            }
            expectEqual(TimeFormatterHelper.formatTime(parsed.startDate, in: sgt), "9:00 AM", "start", failures: &failures)
            expectEqual(TimeFormatterHelper.formatTime(end, in: sgt), "10:30 AM", "end", failures: &failures)
        }

        run("Cross-noon time range: '11-1pm nz'") {
            guard let parsed = TimeParser.parse("11-1pm nz", referenceDate: dec7, localTimeZone: sgt),
                  let end = parsed.endDate else {
                failures.append("parse returned nil or no end"); return
            }
            expectEqual(TimeFormatterHelper.formatTime(parsed.startDate, in: parsed.sourceCity.timeZone), "11:00 AM", "nz start", failures: &failures)
            expectEqual(TimeFormatterHelper.formatTime(end, in: parsed.sourceCity.timeZone), "1:00 PM", "nz end", failures: &failures)
            expectEqual(TimeFormatterHelper.formatTime(parsed.startDate, in: sgt), "6:00 AM", "sgt start", failures: &failures)
            expectEqual(TimeFormatterHelper.formatTime(end, in: sgt), "8:00 AM", "sgt end", failures: &failures)
        }

        run("Directional conversions: '10am to nz' & '9am sf to london'") {
            guard let toNZ = TimeParser.parse("10am to nz", referenceDate: dec7, localTimeZone: sgt) else {
                failures.append("toNZ nil"); return
            }
            expectEqual(toNZ.sourceCity.identifier, "Asia/Singapore", "src", failures: &failures)
            expectEqual(toNZ.targetCity.identifier, "Pacific/Auckland", "tgt", failures: &failures)
            expectEqual(TimeFormatterHelper.formatTime(toNZ.startDate, in: toNZ.targetCity.timeZone), "3:00 PM", "nz time", failures: &failures)

            guard let sfToLon = TimeParser.parse("9am sf to london", referenceDate: dec7, localTimeZone: sgt) else {
                failures.append("sfToLon nil"); return
            }
            expectEqual(TimeFormatterHelper.formatTime(sfToLon.startDate, in: sfToLon.targetCity.timeZone), "5:00 PM", "london time", failures: &failures)
        }

        run("Nickname lookup: '3pm alex'") {
            var nz = WorldDirectory.all.first(where: { $0.identifier == "Pacific/Auckland" })!
            nz.nickname = "Alex"
            guard let parsed = TimeParser.parse("3pm alex", referenceDate: dec7, localTimeZone: sgt, pinnedCities: [nz]) else {
                failures.append("alex nil"); return
            }
            expectEqual(parsed.sourceCity.identifier, "Pacific/Auckland", "source", failures: &failures)
            expectEqual(TimeFormatterHelper.formatTime(parsed.startDate, in: sgt), "10:00 AM", "sgt time", failures: &failures)
        }

        run("Half-hour timezone (India IST)") {
            guard let parsed = TimeParser.parse("6pm india", referenceDate: dec7, localTimeZone: sgt) else {
                failures.append("india nil"); return
            }
            expectEqual(TimeFormatterHelper.formatTime(parsed.startDate, in: sgt), "8:30 PM", "sgt time", failures: &failures)
            expectEqual(TimeFormatterHelper.relativeOffsetLabel(from: sgt, to: parsed.sourceCity.timeZone, at: dec7), "−2.5h", "offset", failures: &failures)
        }

        run("Zone-only lookup: 'nz'") {
            guard let parsed = TimeParser.parse("nz", referenceDate: dec7, localTimeZone: sgt) else {
                failures.append("nz nil"); return
            }
            expectEqual(parsed.isZoneOnlyLookup, true, "zone only", failures: &failures)
            expectEqual(TimeFormatterHelper.formatTime(parsed.startDate, in: parsed.sourceCity.timeZone), "5:00 PM", "nz now", failures: &failures)
        }

        run("Relative offset: 'in 3 hours'") {
            guard let parsed = TimeParser.parse("in 3 hours", referenceDate: dec7, localTimeZone: sgt) else {
                failures.append("relative nil"); return
            }
            expectEqual(TimeFormatterHelper.formatTime(parsed.startDate, in: sgt), "3:00 PM", "in 3h", failures: &failures)
        }

        run("Numeric UTC offset: '3pm utc+13'") {
            guard let parsed = TimeParser.parse("3pm utc+13", referenceDate: dec7, localTimeZone: sgt) else {
                failures.append("utc+13 nil"); return
            }
            expectEqual(TimeFormatterHelper.formatTime(parsed.startDate, in: sgt), "10:00 AM", "sgt time", failures: &failures)
        }

        run("Date modifiers: 'tomorrow 3pm nz' & 'dec 15 4pm nz'") {
            guard let tmrw = TimeParser.parse("tomorrow 3pm nz", referenceDate: dec7, localTimeZone: sgt) else {
                failures.append("tmrw nil"); return
            }
            expectEqual(TimeFormatterHelper.formatShortDate(tmrw.startDate, in: sgt), "Tue, Dec 8", "tmrw date", failures: &failures)
            expectEqual(TimeFormatterHelper.formatTime(tmrw.startDate, in: sgt), "10:00 AM", "tmrw time", failures: &failures)

            guard let dec15 = TimeParser.parse("dec 15 4pm nz", referenceDate: dec7, localTimeZone: sgt) else {
                failures.append("dec15 nil"); return
            }
            expectEqual(TimeFormatterHelper.formatShortDate(dec15.startDate, in: sgt), "Tue, Dec 15", "dec15 date", failures: &failures)
            expectEqual(TimeFormatterHelper.formatTime(dec15.startDate, in: sgt), "11:00 AM", "dec15 time", failures: &failures)
        }

        print("\nResults: \(passed) passed, \(failures.count) failed")
        for f in failures {
            print("  \(f)")
        }
        exit(failures.isEmpty ? 0 : 1)
    }
}
