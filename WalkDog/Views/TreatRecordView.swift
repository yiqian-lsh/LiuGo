import SwiftUI

private struct RewardRecordDaySection: Identifiable {
    let id: Date
    let date: Date
    let records: [RewardRecord]
    
    var kindSections: [RewardRecordKindSection] {
        RewardRecord.RewardKind.allCases.compactMap { kind in
            let kindRecords = records
                .filter { $0.kind == kind }
                .sorted { $0.date > $1.date }
            guard !kindRecords.isEmpty else { return nil }
            return RewardRecordKindSection(kind: kind, records: kindRecords)
        }
    }

    var totalCoins: Int {
        records.filter { $0.kind == .coin }.reduce(0) { $0 + $1.amount }
    }

    var totalTreats: Int {
        records.filter { $0.kind == .treat }.reduce(0) { $0 + $1.amount }
    }
}

private struct RewardRecordKindSection: Identifiable {
    let kind: RewardRecord.RewardKind
    let records: [RewardRecord]
    
    var id: RewardRecord.RewardKind { kind }
    var total: Int { records.reduce(0) { $0 + $1.amount } }
    var items: [RewardRecordDisplayItem] {
        let grouped = Dictionary(grouping: records) { record in
            RewardRecordDisplayItem.groupKey(for: record)
        }

        return grouped.values
            .map { RewardRecordDisplayItem(records: $0.sorted { $0.date > $1.date }) }
            .sorted { $0.date > $1.date }
    }
    
    var title: String {
        switch kind {
        case .coin: return "金币奖励"
        case .treat: return "零食奖励"
        }
    }
}

private struct RewardRecordDisplayItem: Identifiable {
    let id: String
    let records: [RewardRecord]

    init(records: [RewardRecord]) {
        self.records = records
        self.id = records.first.map { Self.groupKey(for: $0) } ?? UUID().uuidString
    }

    static func groupKey(for record: RewardRecord) -> String {
        [
            record.kind.rawValue,
            record.source.rawValue,
            record.title,
            record.detail
        ].joined(separator: "|")
    }

    var representative: RewardRecord { records[0] }
    var amount: Int { records.reduce(0) { $0 + $1.amount } }
    var count: Int { records.count }
    var date: Date { records.map(\.date).max() ?? representative.date }
    var firstDate: Date { records.map(\.date).min() ?? representative.date }
    var lastDate: Date { records.map(\.date).max() ?? representative.date }
}

struct TreatRecordView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var storage = StorageService.shared

    private var records: [RewardRecord] {
        storage.rewardRecords.sorted { $0.date > $1.date }
    }

    private var daySections: [RewardRecordDaySection] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: records) { record in
            calendar.startOfDay(for: record.date)
        }

        return grouped.map { day, records in
            RewardRecordDaySection(
                id: day,
                date: day,
                records: records.sorted { $0.date > $1.date }
            )
        }
        .sorted { $0.date > $1.date }
    }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 14) {
                    if daySections.isEmpty {
                        emptyState
                    } else {
                        ForEach(daySections) { section in
                            RewardDaySectionView(section: section)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 28)
            }
            .background(RewardRecordStyle.background.ignoresSafeArea())
            .navigationTitle("奖励记录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") { dismiss() }
                        .foregroundColor(RewardRecordStyle.ink)
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "tray")
                .font(.system(size: 38, weight: .medium))
                .foregroundColor(RewardRecordStyle.muted.opacity(0.55))
            Text("还没有奖励记录")
                .dymonFont(size: 19, weight: .semibold)
                .foregroundColor(RewardRecordStyle.ink)
            Text("签到、遛狗、扭蛋和任务奖励都会自动出现在这里")
                .font(.system(size: 13))
                .multilineTextAlignment(.center)
                .foregroundColor(RewardRecordStyle.muted)
                .padding(.horizontal, 24)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 52)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

private struct RewardDaySectionView: View {
    let section: RewardRecordDaySection

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(.horizontal, 14)
                .padding(.top, 14)
                .padding(.bottom, 10)

            Divider()
                .padding(.leading, 14)

            VStack(spacing: 0) {
                ForEach(Array(section.kindSections.enumerated()), id: \.element.id) { index, kindSection in
                    RewardKindGroupView(section: kindSection)
                    if index < section.kindSections.count - 1 {
                        Divider()
                            .padding(.leading, 14)
                    }
                }
            }
        }
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .shadow(color: Color.black.opacity(0.04), radius: 10, y: 3)
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 3) {
                Text(dayTitle(section.date))
                    .dymonFont(size: 20, weight: .bold)
                    .foregroundColor(RewardRecordStyle.ink)
                Text(weekdayTitle(section.date))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(RewardRecordStyle.muted)
            }

            Spacer()

            HStack(spacing: 8) {
                if section.totalCoins > 0 {
                    totalChip(kind: .coin, amount: section.totalCoins)
                }
                if section.totalTreats > 0 {
                    totalChip(kind: .treat, amount: section.totalTreats)
                }
            }
        }
    }

    private func totalChip(kind: RewardRecord.RewardKind, amount: Int) -> some View {
        HStack(spacing: 4) {
            Image(kind.iconName)
                .resizable()
                .frame(width: 14, height: 14)
            Text("+\(amount)")
                .dymonFont(size: 15, weight: .bold)
                .foregroundColor(kind == .coin ? RewardRecordStyle.gold : RewardRecordStyle.coral)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
    }

    private func dayTitle(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "M月d日"
        return formatter.string(from: date)
    }

    private func weekdayTitle(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE"
        return formatter.string(from: date)
    }
}

private struct RewardKindGroupView: View {
    let section: RewardRecordKindSection
    
    private let columns = [
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8)
    ]
    
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(section.kind.iconName)
                    .resizable()
                    .frame(width: 30, height: 30)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(section.title)
                        .dymonFont(size: 18, weight: .bold)
                        .foregroundColor(RewardRecordStyle.ink)
                    Text("\(section.records.count) 条记录")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(RewardRecordStyle.muted)
                }
                
                Spacer()
                
                Text("+\(section.total)")
                    .dymonFont(size: 22, weight: .bold)
                    .foregroundColor(kindColor)
            }
            .padding(.horizontal, 14)
            .padding(.top, 14)
            .padding(.bottom, 8)
            
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(section.items) { item in
                    RewardRecordMiniCard(item: item)
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 14)
        }
    }
    
    private var kindColor: Color {
        section.kind == .coin ? RewardRecordStyle.gold : RewardRecordStyle.coral
    }
}

private struct RewardRecordMiniCard: View {
    let item: RewardRecordDisplayItem

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text(record.source.label)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(RewardRecordStyle.green)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(RewardRecordStyle.green.opacity(0.1))
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                
                Spacer(minLength: 4)
                
                Text("+\(item.amount)")
                    .dymonFont(size: 17, weight: .bold)
                    .foregroundColor(kindColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }
            
            Text(primaryText)
                .dymonFont(size: 15, weight: .semibold)
                .foregroundColor(RewardRecordStyle.ink)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            
            Spacer(minLength: 0)
            
            Text(footerText)
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundColor(RewardRecordStyle.muted.opacity(0.82))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(10)
        .frame(maxWidth: .infinity, minHeight: 86, alignment: .topLeading)
        .background(Color(hex: "F8F5EF"))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private var record: RewardRecord {
        item.representative
    }

    private var kindColor: Color {
        record.kind == .coin ? RewardRecordStyle.gold : RewardRecordStyle.coral
    }
    
    private var displayTitle: String {
        record.title == "遛狗里程碑" ? "遛狗里程" : record.title
    }
    
    private var primaryText: String {
        switch record.source {
        case .dailyTask, .weeklyChallenge, .signIn, .gacha:
            return record.detail.isEmpty ? displayTitle : record.detail
        default:
            return displayTitle
        }
    }
    
    private var footerText: String {
        var pieces: [String] = []
        
        if item.count > 1 {
            pieces.append("\(item.count) 次")
        }

        if shouldShowTitleInFooter {
            pieces.append(displayTitle)
        }
        
        if !record.detail.isEmpty && record.detail != primaryText {
            pieces.append(record.detail)
        }
        
        pieces.append(timeRangeTitle)
        return pieces.joined(separator: " · ")
    }
    
    private var shouldShowTitleInFooter: Bool {
        displayTitle != primaryText
            && displayTitle != record.source.label
            && !displayTitle.contains("奖励")
    }

    private func timeTitle(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    private var timeRangeTitle: String {
        guard item.count > 1 else { return timeTitle(record.date) }
        let start = timeTitle(item.firstDate)
        let end = timeTitle(item.lastDate)
        return start == end ? start : "\(start)-\(end)"
    }
}

private enum RewardRecordStyle {
    static let background = Color(hex: "F6F7F1")
    static let ink = Color(hex: "28312D")
    static let muted = Color(hex: "7A817B")
    static let green = Color(hex: "4E8F6A")
    static let gold = Color(hex: "C89B3C")
    static let coral = Color(hex: "D86C56")
}
