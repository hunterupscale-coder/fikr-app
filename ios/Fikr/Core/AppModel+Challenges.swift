import Foundation
import UIKit

extension AppModel {
    // MARK: Challenges

    var activeChallenges: [ChallengeEnrollment] { challenges.filter { $0.finishedOn == nil } }

    var finishedChallenges: [ChallengeEnrollment] {
        challenges.filter { $0.finishedOn != nil }.sorted { ($0.finishedOn ?? "") > ($1.finishedOn ?? "") }
    }

    /// Challenges that can be joined today, with the day each would start.
    var offeredChallenges: [(kind: ChallengeKind, start: String)] {
        ChallengeKind.allCases.filter { $0 != .comeback }.compactMap { kind in
            guard let start = ChallengeEngine.offer(kind, today: Date(), offset: hijriOffset) else { return nil }
            // One of each at a time, and a seasonal one only once a season.
            if challenges.contains(where: { $0.kind == kind && ($0.finishedOn == nil || $0.start == start) }) { return nil }
            return (kind, start)
        }
    }

    /// The seasonal challenge on offer right now (Shawwal or Dhul Hijjah), if any.
    var seasonalOffer: (kind: ChallengeKind, start: String)? {
        offeredChallenges.first { $0.kind != .forty }
    }

    func progress(of challenge: ChallengeEnrollment) -> ChallengeEngine.Progress {
        let today = DayKey.today()
        let read = Set(readingDays.filter { $0.value.portions > 0 }.keys)
        let kept = streak.graceDays.union(streak.madeUpDays).union(readingLog.excusedDays(today: today))
        return ChallengeEngine.progress(challenge, read: read, kept: kept, today: today)
    }

    func join(_ kind: ChallengeKind) {
        guard !activeChallenges.contains(where: { $0.kind == kind }),
              let start = ChallengeEngine.offer(kind, today: Date(), offset: hijriOffset) else { return }
        challenges.append(ChallengeEnrollment(kind: kind, start: start, joinedOn: DayKey.today()))
        Analytics.signal("Challenge.joined", ["kind": kind.rawValue])
        UISelectionFeedbackGenerator().selectionChanged()
        evaluateChallenges()
    }

    func leave(_ challenge: ChallengeEnrollment) {
        challenges.removeAll { $0.id == challenge.id }
    }

    /// Closes challenges that were completed, missed or ran out, and records each in the Journal.
    func evaluateChallenges() {
        // Only once the app is on screen with the reading log loaded: closing a challenge
        // against a log that hasn't loaded yet would end it for nothing.
        guard challengesReady, !readingLog.days.isEmpty else { return }
        readingDays = readingLog.days
        let today = DayKey.today()
        var all = challenges
        var celebrate: ChallengeEnrollment?
        for index in all.indices where all[index].finishedOn == nil {
            let p = progress(of: all[index])
            guard p.isComplete || p.isBroken || p.isOver else { continue }
            all[index].finishedOn = today
            all[index].completed = p.isComplete
            let kind = all[index].kind
            let answer = p.isComplete
                ? "Completed: \(kind.length) of \(kind.length) days."
                : "Read \(p.read) of \(kind.length) days."
            readingLog.addJournal(JournalEntry(date: Date(), reference: kind.title,
                                               question: p.isComplete ? "Challenge complete" : "Challenge ended",
                                               answer: answer), day: today)
            if p.isComplete { celebrate = all[index] }
            Analytics.signal(p.isComplete ? "Challenge.completed" : "Challenge.ended",
                             ["kind": kind.rawValue, "read": "\(p.read)"])
        }
        guard all != challenges else { return }
        challenges = all
        journal = readingLog.journalEntries
        readingDays = readingLog.days
        if let celebrate { challengeToCelebrate = celebrate }
    }

    // MARK: Kahf Fridays

    var isFriday: Bool { Calendar.current.component(.weekday, from: Date()) == 6 }

    var isKahfDoneToday: Bool { kahfFridays.contains(DayKey.today()) }

    var kahfAyatToday: Int { kahfAyat[DayKey.today()]?.count ?? 0 }

    var kahfRun: Int { ChallengeEngine.kahfRun(done: kahfFridays, today: DayKey.today()) }

    /// Called as the reader shows ayat of Al-Kahf. On a Friday, reading 100 of its 110 ayat counts.
    func noteKahf(ayat: Set<Int>) {
        guard isFriday, !isKahfDoneToday else { return }
        let today = DayKey.today()
        let seen = Set(kahfAyat[today] ?? []).union(ayat)
        guard seen.count != kahfAyat[today]?.count else { return }
        kahfAyat = [today: seen.sorted()] // only today's are kept
        if seen.count >= ChallengeEngine.kahfAyatNeeded {
            kahfFridays.insert(today)
            Analytics.signal("Kahf.completed", ["run": Analytics.bucket(kahfRun)])
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            rescheduleReminders()
        }
    }
}
