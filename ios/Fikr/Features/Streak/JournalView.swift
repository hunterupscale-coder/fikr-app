import SwiftUI

/// Every reflection the user saved, by day. Private: it never leaves the phone.
struct JournalView: View {
    @EnvironmentObject private var model: AppModel

    private var groups: [(day: String, entries: [JournalEntry])] {
        let grouped = Dictionary(grouping: model.journal) { DayKey.today($0.date) }
        return grouped.keys.sorted(by: >).map { ($0, grouped[$0] ?? []) }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 24) {
                summary
                if model.journal.isEmpty {
                    empty
                } else {
                    ForEach(groups, id: \.day) { group in
                        VStack(alignment: .leading, spacing: 10) {
                            Eyebrow(text: heading(group.day))
                            ForEach(group.entries) { entry in entryCard(entry) }
                        }
                    }
                }
            }
            .padding(24)
        }
        .background(Color.parchment.ignoresSafeArea())
        .foregroundStyle(Color.ink)
        .navigationTitle("Journal")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Your year with the Quran").font(TFont.serif(28, relativeTo: .largeTitle))
            Text("\(model.streak.lifetime) day\(model.streak.lifetime == 1 ? "" : "s") read · \(model.journal.count) reflection\(model.journal.count == 1 ? "" : "s") · only on this phone")
                .font(TFont.ui(14)).foregroundStyle(Color.inkSecondary)
        }
    }

    private var empty: some View {
        Text("After each reading, write a line about what stayed with you. It appears here, so you can look back on it.")
            .font(TFont.ui(16)).foregroundStyle(Color.inkSecondary)
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.card, in: RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.line))
    }

    private func entryCard(_ entry: JournalEntry) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(entry.reference).font(TFont.ui(13, weight: .semibold)).foregroundStyle(Color.sage)
                Spacer()
                Text(entry.date.formatted(date: .omitted, time: .shortened))
                    .font(TFont.ui(12)).foregroundStyle(Color.inkSecondary)
            }
            Text(entry.question).font(TFont.ui(14)).foregroundStyle(Color.inkSecondary)
            Text(entry.answer).font(TFont.serif(19)).fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.line))
        .accessibilityElement(children: .combine)
    }

    private func heading(_ key: String) -> String {
        if key == DayKey.today() { return "Today" }
        if key == DayMath.adding(-1, to: DayKey.today()) { return "Yesterday" }
        return DayMath.startOfDay(key)?.formatted(.dateTime.weekday(.wide).day().month(.wide)) ?? key
    }
}
