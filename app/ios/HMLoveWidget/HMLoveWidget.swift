//
//  HMLoveWidget.swift
//  HMLoveWidget
//
//  Created by 김미진 on 2/26/26.
//

import WidgetKit
import SwiftUI
import UIKit
import AppIntents

// MARK: - Calendar Month Navigation Intents (iOS 17+)

private let calendarAppGroupId = "group.com.jiny.hmlove"
private let calendarMonthKey = "calendarYearMonth"
private let calendarEventMonthsKey = "widgetCalendarEventMonths"
/// 위젯이 표시한 월 중 device/holiday 캐시가 비어있을 수 있는 월 집합.
/// 앱이 포어그라운드 복귀 시 이 집합을 읽어 부족한 월을 채우고 비운다.
/// (위젯 익스텐션은 EventKit 권한이 없어 직접 채울 수 없음.)
private let calendarPendingHydrationKey = "widgetPendingHydrationMonths"

struct CalendarWidgetTheme {
    let id: String
    let backgroundHex: String
    let primaryHex: String
    let textPrimaryHex: String
    let textSecondaryHex: String

    static let themes: [CalendarWidgetTheme] = [
        CalendarWidgetTheme(id: "blush", backgroundHex: "FFF8FA", primaryHex: "EC5F8E", textPrimaryHex: "2E2A33", textSecondaryHex: "7A7480"),
        CalendarWidgetTheme(id: "clean", backgroundHex: "FFFFFF", primaryHex: "E91E63", textPrimaryHex: "303030", textSecondaryHex: "757575"),
        CalendarWidgetTheme(id: "charcoal", backgroundHex: "242124", primaryHex: "FF7AA8", textPrimaryHex: "FFF7FA", textSecondaryHex: "E9B8C8"),
        CalendarWidgetTheme(id: "mint", backgroundHex: "F0FFF8", primaryHex: "00856F", textPrimaryHex: "20302B", textSecondaryHex: "53766B"),
        CalendarWidgetTheme(id: "sky", backgroundHex: "F3FAFF", primaryHex: "1D6FD6", textPrimaryHex: "25313D", textSecondaryHex: "5D728A"),
        CalendarWidgetTheme(id: "mono", backgroundHex: "F6F6F6", primaryHex: "555555", textPrimaryHex: "252525", textSecondaryHex: "6D6D6D")
    ]

    static let defaultTheme = themes[0]

    static func theme(for id: String?) -> CalendarWidgetTheme {
        themes.first { $0.id == id } ?? defaultTheme
    }

    // MARK: 색
    // 기본("blush") 테마는 앱에서 고른 색을, 나머지는 테마 고유 색을 쓴다.

    var isDefault: Bool { id == "blush" }
    var primary: Color { isDefault ? WidgetPalette.me : Color(hex: primaryHex) }
    var textPrimary: Color { isDefault ? WidgetPalette.textPrimary : Color(hex: textPrimaryHex) }
    var textSecondary: Color { isDefault ? WidgetPalette.textSecondary : Color(hex: textSecondaryHex) }
    var background: Color { isDefault ? WidgetPalette.background : Color(hex: backgroundHex) }
    var card: Color { isDefault ? WidgetPalette.card : Color(hex: textPrimaryHex).opacity(0.07) }
    var onPrimary: Color { isDefault ? WidgetPalette.onPrimary : Color(hex: backgroundHex) }
}

@available(iOS 17.0, *)
enum WidgetThemeOption: String, AppEnum {
    case blush
    case clean
    case charcoal
    case mint
    case sky
    case mono

    static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "테마")
    static var caseDisplayRepresentations: [WidgetThemeOption: DisplayRepresentation] = [
        .blush: DisplayRepresentation(title: "우리 색"),
        .clean: DisplayRepresentation(title: "화이트"),
        .charcoal: DisplayRepresentation(title: "차콜"),
        .mint: DisplayRepresentation(title: "민트"),
        .sky: DisplayRepresentation(title: "스카이"),
        .mono: DisplayRepresentation(title: "모노"),
    ]
}

@available(iOS 17.0, *)
struct HMLoveWidgetConfigurationIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "위젯 설정"
    static var description = IntentDescription("우리연애 위젯 테마를 선택합니다.")

    @Parameter(title: "테마")
    var theme: WidgetThemeOption?
}

@available(iOS 16.0, *)
private func calendarMonthFormatter() -> DateFormatter {
    let formatter = DateFormatter()
    formatter.dateFormat = "yyyy-MM"
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.calendar = Calendar(identifier: .gregorian)
    return formatter
}

@available(iOS 16.0, *)
private func shiftCalendarWidgetMonth(by months: Int) {
    guard let defaults = UserDefaults(suiteName: calendarAppGroupId) else { return }
    let formatter = calendarMonthFormatter()
    let cached = defaults.string(forKey: calendarMonthKey) ?? ""
    let base = cached.isEmpty ? Date() : (formatter.date(from: cached) ?? Date())
    let calendar = Calendar(identifier: .gregorian)
    guard let newDate = calendar.date(byAdding: .month, value: months, to: base) else { return }
    let newYearMonth = formatter.string(from: newDate)
    defaults.set(newYearMonth, forKey: calendarMonthKey)
    markPendingHydration(defaults: defaults, yearMonth: newYearMonth)
}

@available(iOS 16.0, *)
private func resetCalendarWidgetMonthToToday() {
    guard let defaults = UserDefaults(suiteName: calendarAppGroupId) else { return }
    let yearMonth = calendarMonthFormatter().string(from: Date())
    defaults.set(yearMonth, forKey: calendarMonthKey)
    markPendingHydration(defaults: defaults, yearMonth: yearMonth)
}

/// 위젯이 표시한 월을 pending 집합에 추가. 앱이 다음 resumed에서 읽어 채움.
private func markPendingHydration(defaults: UserDefaults, yearMonth: String) {
    guard !yearMonth.isEmpty else { return }
    let existing = defaults.string(forKey: calendarPendingHydrationKey) ?? ""
    let decoded = (existing.data(using: .utf8).flatMap {
        try? JSONSerialization.jsonObject(with: $0) as? [String]
    }) ?? []
    var months = Set(decoded.filter { !$0.isEmpty })
    guard months.insert(yearMonth).inserted else { return }
    let sorted = months.sorted()
    if let jsonData = try? JSONSerialization.data(withJSONObject: sorted),
       let jsonString = String(data: jsonData, encoding: .utf8) {
        defaults.set(jsonString, forKey: calendarPendingHydrationKey)
    }
}

private func trackCachedMonth(defaults: UserDefaults, storageKey: String, yearMonth: String) {
    let existing = defaults.string(forKey: storageKey) ?? ""
    let data = existing.data(using: .utf8)
    let decoded = (data.flatMap {
        try? JSONSerialization.jsonObject(with: $0) as? [String]
    }) ?? []
    var months = Set(decoded.filter { !$0.isEmpty })
    if months.insert(yearMonth).inserted {
        let sorted = months.sorted()
        if let jsonData = try? JSONSerialization.data(withJSONObject: sorted),
           let jsonString = String(data: jsonData, encoding: .utf8) {
            defaults.set(jsonString, forKey: storageKey)
        }
    }
}

@available(iOS 17.0, *)
struct PrevMonthIntent: AppIntent {
    static var title: LocalizedStringResource = "이전 달"
    static var description = IntentDescription("캘린더 위젯에서 이전 달로 이동합니다.")

    func perform() async throws -> some IntentResult {
        shiftCalendarWidgetMonth(by: -1)
        WidgetCenter.shared.reloadTimelines(ofKind: "HMLoveWidget")
        return .result()
    }
}

@available(iOS 17.0, *)
struct NextMonthIntent: AppIntent {
    static var title: LocalizedStringResource = "다음 달"
    static var description = IntentDescription("캘린더 위젯에서 다음 달로 이동합니다.")

    func perform() async throws -> some IntentResult {
        shiftCalendarWidgetMonth(by: 1)
        WidgetCenter.shared.reloadTimelines(ofKind: "HMLoveWidget")
        return .result()
    }
}

@available(iOS 17.0, *)
struct TodayMonthIntent: AppIntent {
    static var title: LocalizedStringResource = "이번 달"
    static var description = IntentDescription("캘린더 위젯에서 오늘이 포함된 달로 이동합니다.")

    func perform() async throws -> some IntentResult {
        resetCalendarWidgetMonthToToday()
        WidgetCenter.shared.reloadTimelines(ofKind: "HMLoveWidget")
        return .result()
    }
}

// MARK: - Data

struct CalendarEventData {
    let date: Date
    let title: String
    let color: String
    let isAnniversary: Bool
    let eventType: String // "schedule", "anniversary", "feed"
    /// "me" | "you" | "us" | "holiday". 예전 데이터에는 없다.
    var owner: String? = nil

    /// 누구 일정인지 알면 고른 색 조합으로, 모르면 일정 색 그대로.
    var tint: Color {
        switch owner {
        case "me": return WidgetPalette.me
        case "you": return WidgetPalette.you
        case "us": return WidgetPalette.us
        case "holiday": return WidgetPalette.holiday
        default: return Color(hex: color.replacingOccurrences(of: "#", with: ""))
        }
    }

    var sortPriority: Int {
        if isAnniversary { return 0 }
        switch eventType {
        case "schedule": return 1
        case "device": return 2
        default: return 3 // feed, etc.
        }
    }

    static func defaultColor(eventType: String, isAnniversary: Bool) -> String {
        if isAnniversary { return "#E91E63" }
        switch eventType {
        case "schedule": return "#1976D2"
        case "device": return "#4CAF50"
        case "feed": return "#FF9800"
        default: return "#E91E63"
        }
    }
}

/// 앱의 일정 점과 같은 규칙.
func ownerFromServer(_ dict: [String: Any], eventType: String, isAnniversary: Bool) -> String? {
    if eventType == "holiday" { return "holiday" }
    if isAnniversary || eventType == "anniversary" { return "us" }
    if eventType == "device" { return "me" }
    guard let createdBy = dict["createdBy"] as? String, !createdBy.isEmpty else { return "us" }
    guard let myId = UserDefaults(suiteName: "group.com.jiny.hmlove")?.string(forKey: "myUserId") else { return nil }
    return createdBy == myId ? "me" : "you"
}

struct CoupleData {
    let isConnected: Bool
    let myName: String
    let partnerName: String
    let daysTogether: Int
    let startDate: String
    let nextAnniversaryName: String?
    let nextAnniversaryDaysLeft: Int?
    let myMoodEmoji: String
    let partnerMoodEmoji: String
    /// 기분 키("happy" 등). 없으면 이모지에서 역변환해 채운다. nil 이면 무표정 얼굴.
    let myMoodKey: String?
    let partnerMoodKey: String?
    let todaySchedule: String
    let calendarEvents: [CalendarEventData]
    let calendarYearMonth: String
    let calendarTheme: CalendarWidgetTheme
    /// yyyy-MM-dd → 휴일명 맵. 빈 맵이면 휴일 오버레이가 꺼져있거나 그 달에 휴일이 없음.
    /// 셀에 빨간 텍스트로 표시(배경 없음) + 날짜 숫자 빨간색 처리.
    let holidayTitles: [String: String]

    static let placeholder = CoupleData(
        isConnected: true,
        myName: "나",
        partnerName: "상대방",
        daysTogether: 365,
        startDate: "2025.02.26",
        nextAnniversaryName: "500일",
        nextAnniversaryDaysLeft: 135,
        myMoodEmoji: "🥰",
        partnerMoodEmoji: "😊",
        myMoodKey: "love",
        partnerMoodKey: "happy",
        todaySchedule: "데이트 약속",
        calendarEvents: [],
        calendarYearMonth: "",
        calendarTheme: .defaultTheme,
        holidayTitles: [:]
    )

    static let notConnected = CoupleData(
        isConnected: false,
        myName: "", partnerName: "",
        daysTogether: 0, startDate: "",
        nextAnniversaryName: nil, nextAnniversaryDaysLeft: nil,
        myMoodEmoji: "", partnerMoodEmoji: "",
        myMoodKey: nil, partnerMoodKey: nil,
        todaySchedule: "",
        calendarEvents: [],
        calendarYearMonth: "",
        calendarTheme: .defaultTheme,
        holidayTitles: [:]
    )
}

// MARK: - Timeline

struct CoupleEntry: TimelineEntry {
    let date: Date
    let data: CoupleData
    var pokeSent = false
}

@available(iOS 17.0, *)
struct CoupleTimelineProvider: AppIntentTimelineProvider {
    typealias Intent = HMLoveWidgetConfigurationIntent
    let appGroupId = "group.com.jiny.hmlove"

    func placeholder(in context: Context) -> CoupleEntry {
        CoupleEntry(date: Date(), data: .placeholder)
    }

    func snapshot(for configuration: HMLoveWidgetConfigurationIntent, in context: Context) async -> CoupleEntry {
        CoupleEntry(date: Date(), data: loadData(configuration: configuration))
    }

    func timeline(for configuration: HMLoveWidgetConfigurationIntent, in context: Context) async -> Timeline<CoupleEntry> {
        await withCheckedContinuation { continuation in
            fetchFromServer(configuration: configuration) { serverData in
            let data = serverData ?? self.loadData(configuration: configuration)
            let now = Date()
            let calendar = Calendar.current

            // Create entry for now
            let currentEntry = CoupleEntry(date: now, data: data)

            // Schedule next update at midnight so D-Day rolls over
            var nextMidnight = calendar.startOfDay(for: calendar.date(byAdding: .day, value: 1, to: now)!)
            // Also refresh every 30 minutes for mood/schedule updates
            let next30Min = calendar.date(byAdding: .minute, value: 30, to: now)!
            let nextUpdate = min(nextMidnight, next30Min)

            // If midnight is within 30 min, create an entry for midnight with recalculated data
            var entries = [currentEntry]
            if nextMidnight.timeIntervalSince(now) < 30 * 60 {
                let midnightData = self.loadData(configuration: configuration)
                entries.append(CoupleEntry(date: nextMidnight, data: midnightData))
                // After midnight entry, schedule next refresh 30 min later
                nextMidnight = calendar.date(byAdding: .minute, value: 30, to: nextMidnight)!
            }

            // 콕 쿨타임: 그동안은 '보냈어요', 끝나는 시각에 버튼을 되돌린다.
            if let until = PokeIntent.coolingDownUntil {
                entries.append(CoupleEntry(date: until, data: data))
                entries.sort { $0.date < $1.date }
                for i in entries.indices { entries[i].pokeSent = entries[i].date < until }
            }

            let timeline = Timeline(entries: entries, policy: .after(nextUpdate))
                continuation.resume(returning: timeline)
            }
        }
    }

    private func fetchFromServer(
        configuration: HMLoveWidgetConfigurationIntent,
        completion: @escaping (CoupleData?) -> Void
    ) {
        guard let defaults = UserDefaults(suiteName: appGroupId),
              let token = defaults.string(forKey: "authToken"),
              let baseUrl = defaults.string(forKey: "apiBaseUrl"),
              !token.isEmpty else {
            completion(nil)
            return
        }

        let now = Date()
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)

        // Fetch the month currently displayed in the widget (may differ from
        // the real current month due to user navigation via prev/next buttons).
        let displayedYearMonth: String = {
            let cached = defaults.string(forKey: "calendarYearMonth") ?? ""
            if !cached.isEmpty, formatter.date(from: cached) != nil {
                return cached
            }
            return formatter.string(from: now)
        }()
        let yearMonth = displayedYearMonth
        let currentYearMonth = formatter.string(from: now)

        // 위젯이 표시 중인 월을 항상 pending hydration에 마킹. 앱이 다음 포어그라운드
        // 복귀 시 device/holiday 캐시를 채워준다 (위젯은 EventKit 권한 없음).
        markPendingHydration(defaults: defaults, yearMonth: yearMonth)

        guard let url = URL(string: "\(baseUrl)/calendar/\(yearMonth)") else {
            completion(nil)
            return
        }

        // 토큰 만료 시 1회 refresh 후 재시도. 두들 위젯과 동일한 패턴을 재사용한다.
        func attempt(authToken: String, allowRefresh: Bool) {
            var request = URLRequest(url: url)
            request.setValue("Bearer \(authToken)", forHTTPHeaderField: "Authorization")
            request.timeoutInterval = 10

            URLSession.shared.dataTask(with: request) { data, response, error in
                // 401/403 → refresh 토큰으로 갱신 후 재시도. 실패하면 stale 캐시로 폴백.
                if allowRefresh,
                   let http = response as? HTTPURLResponse,
                   http.statusCode == 401 || http.statusCode == 403 {
                    DoodleWidgetTokenRefresher.refresh(
                        defaults: defaults, baseUrl: baseUrl
                    ) { newToken in
                        if let newToken = newToken {
                            attempt(authToken: newToken, allowRefresh: false)
                        } else {
                            completion(nil)
                        }
                    }
                    return
                }

                guard let data = data, error == nil,
                      let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let events = json["events"] as? [[String: Any]] else {
                    completion(nil)
                    return
                }

                // Find today's events (only meaningful when fetching the current month)
                let dayFormatter = DateFormatter()
                dayFormatter.dateFormat = "yyyy-MM-dd"
                dayFormatter.locale = Locale(identifier: "en_US_POSIX")
                dayFormatter.calendar = Calendar(identifier: .gregorian)
                let todayStr = dayFormatter.string(from: now)

                if yearMonth == currentYearMonth {
                    let todayEvents = events.filter { event in
                        guard let dateStr = event["date"] as? String else { return false }
                        return dateStr.hasPrefix(todayStr)
                    }

                    let titles = todayEvents.compactMap { $0["title"] as? String }
                    let schedule = Array(titles.prefix(3)).map { "• \($0)" }.joined(separator: "\n")
                    defaults.set(schedule, forKey: "todaySchedule")
                }

                // Save calendar events for large widget (filter out auto events only).
                // Cache per-month so navigation (prev/next) can render without re-fetching.
                let widgetEvents = events.filter { event in
                    let isAuto = event["_auto"] as? Bool ?? false
                    return !isAuto
                }
                if let eventsJsonData = try? JSONSerialization.data(withJSONObject: widgetEvents),
                   let jsonString = String(data: eventsJsonData, encoding: .utf8) {
                    defaults.set(jsonString, forKey: "calendarEvents_\(yearMonth)")
                    trackCachedMonth(
                        defaults: defaults,
                        storageKey: calendarEventMonthsKey,
                        yearMonth: yearMonth
                    )
                    if yearMonth == currentYearMonth {
                        // Preserve legacy key for backwards compat
                        defaults.set(jsonString, forKey: "calendarEvents")
                    }
                }

                // Also update mood from server
                if let moods = json["moods"] as? [String: Any],
                   let todayMoods = moods[todayStr] as? [[String: Any]] {
                    for mood in todayMoods {
                        if let emoji = mood["emoji"] as? String {
                            let moodEmoji = Self.moodToEmoji(emoji)
                            // Just update first mood found (could be improved)
                            if defaults.string(forKey: "myMoodEmoji") == "😶" || defaults.string(forKey: "myMoodEmoji") == nil {
                                defaults.set(moodEmoji, forKey: "myMoodEmoji")
                                // 서버 응답의 값이 기분 키이므로 키도 함께 저장 (이모지는 레거시 폴백)
                                if resolveWidgetMoodKey(key: emoji, emoji: nil) != nil {
                                    defaults.set(emoji, forKey: "myMoodKey")
                                }
                            }
                        }
                    }
                }

                completion(self.loadData(configuration: configuration))
            }.resume()
        }

        attempt(authToken: token, allowRefresh: true)
    }

    private static func moodToEmoji(_ key: String) -> String {
        let map: [String: String] = [
            "happy": "😊", "love": "🥰", "excited": "🤩",
            "grateful": "🙏", "peaceful": "😌", "proud": "😎",
            "missing": "🥺", "bored": "😐", "sad": "😢",
            "angry": "😤", "tired": "😴", "stressed": "😩"
        ]
        return map[key] ?? "😶"
    }

    private func loadData(configuration: HMLoveWidgetConfigurationIntent) -> CoupleData {
        guard let defaults = UserDefaults(suiteName: appGroupId) else {
            return .notConnected
        }

        let isConnected = defaults.bool(forKey: "isConnected")
        if !isConnected {
            return .notConnected
        }

        let startDateStr = defaults.string(forKey: "startDate") ?? ""

        // Calculate daysTogether from startDate so it updates even without opening the app
        let daysTogether: Int
        let nextAnniversaryName: String?
        let nextAnniversaryDaysLeft: Int?

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy.MM.dd"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        if let startDate = formatter.date(from: startDateStr) {
            let calendar = Calendar.current
            let now = Date()
            daysTogether = calendar.dateComponents([.day], from: calendar.startOfDay(for: startDate), to: calendar.startOfDay(for: now)).day! + 1

            // Calculate next anniversary
            let result = Self.calcNextAnniversary(startDate: startDate, now: now)
            nextAnniversaryName = result?.name
            nextAnniversaryDaysLeft = result?.daysLeft
        } else {
            // Fallback to stored values if date parsing fails
            daysTogether = defaults.integer(forKey: "daysTogether")
            nextAnniversaryName = defaults.string(forKey: "nextAnniversaryName")
            nextAnniversaryDaysLeft = defaults.object(forKey: "nextAnniversaryDaysLeft") as? Int
        }

        // Parse calendar events for the currently displayed month.
        // Prefer per-month cache (calendarEvents_{ym}); fall back to legacy blob.
        let calendarYearMonth = defaults.string(forKey: "calendarYearMonth") ?? ""
        // 사용자가 prev/next/today를 한 번도 안 누르면 calendarYearMonth는 빈 문자열.
        // 이때도 그리드는 현재 월(`displayDate` fallback)을 렌더하므로 per-month
        // 키를 읽을 때도 동일하게 현재 월로 fallback해야 device/holiday 데이터가 정상 표시됨.
        let monthFormatterForFallback = DateFormatter()
        monthFormatterForFallback.dateFormat = "yyyy-MM"
        monthFormatterForFallback.locale = Locale(identifier: "en_US_POSIX")
        monthFormatterForFallback.calendar = Calendar(identifier: .gregorian)
        let effectiveYearMonth = calendarYearMonth.isEmpty
            ? monthFormatterForFallback.string(from: Date())
            : calendarYearMonth
        let perMonthEventsJson: String? =
            defaults.string(forKey: "calendarEvents_\(effectiveYearMonth)")
        let resolvedEventsJson = perMonthEventsJson ?? defaults.string(forKey: "calendarEvents")
        var calendarEvents: [CalendarEventData] =
            Self.parseWidgetEvents(resolvedEventsJson)

        // Merge device calendar overlay, if the user has device sync enabled.
        // Device events live under a separate per-month key so a server-side
        // timeline refresh doesn't accidentally wipe them.
        let deviceCalendarEnabled = defaults.bool(forKey: "deviceCalendarEnabled")
        if deviceCalendarEnabled {
            let deviceJson = defaults.string(
                forKey: "deviceCalendarEvents_\(effectiveYearMonth)"
            )
            calendarEvents.append(contentsOf: Self.parseWidgetEvents(deviceJson))
        }

        // Auto-detected OS holiday overlay (separate toggle).
        // 셀에 휴일명을 빨간 텍스트로 표시 + 날짜 숫자도 빨간색.
        var holidayTitles: [String: String] = [:]
        let holidayEnabled = defaults.bool(forKey: "holidayOverlayEnabled")
        if holidayEnabled {
            let holidayJson = defaults.string(
                forKey: "holidayEvents_\(effectiveYearMonth)"
            )
            holidayTitles = Self.parseHolidayTitles(holidayJson)
        }

        let myMoodEmoji = defaults.string(forKey: "myMoodEmoji") ?? "😶"
        let partnerMoodEmoji = defaults.string(forKey: "partnerMoodEmoji") ?? "😶"

        return CoupleData(
            isConnected: true,
            myName: defaults.string(forKey: "myName") ?? "나",
            partnerName: defaults.string(forKey: "partnerName") ?? "상대방",
            daysTogether: daysTogether,
            startDate: startDateStr,
            nextAnniversaryName: nextAnniversaryName,
            nextAnniversaryDaysLeft: nextAnniversaryDaysLeft,
            myMoodEmoji: myMoodEmoji,
            partnerMoodEmoji: partnerMoodEmoji,
            myMoodKey: resolveWidgetMoodKey(key: defaults.string(forKey: "myMoodKey"), emoji: myMoodEmoji),
            partnerMoodKey: resolveWidgetMoodKey(key: defaults.string(forKey: "partnerMoodKey"), emoji: partnerMoodEmoji),
            todaySchedule: defaults.string(forKey: "todaySchedule") ?? "",
            calendarEvents: calendarEvents,
            calendarYearMonth: calendarYearMonth,
            calendarTheme: CalendarWidgetTheme.theme(
                for: configuration.theme?.rawValue
            ),
            holidayTitles: holidayTitles
        )
    }

    private static func parseHolidayTitles(_ json: String?) -> [String: String] {
        guard let json = json,
              let data = json.data(using: .utf8),
              let array = try? JSONSerialization.jsonObject(with: data)
                as? [[String: Any]] else {
            return [:]
        }
        var titles: [String: String] = [:]
        for dict in array {
            guard let raw = dict["date"] as? String,
                  let title = dict["title"] as? String else { continue }
            let prefix = String(raw.prefix(10))
            if !prefix.isEmpty && !title.isEmpty && titles[prefix] == nil {
                titles[prefix] = title
            }
        }
        return titles
    }

    private func loadData() -> CoupleData {
        loadData(configuration: HMLoveWidgetConfigurationIntent())
    }

    /// Decode the widget-serialized event JSON blob into [CalendarEventData].
    /// Used for both the server events blob and the device-calendar overlay
    /// so the two can share a single parser.
    private static func parseWidgetEvents(_ json: String?) -> [CalendarEventData] {
        guard let json = json,
              let data = json.data(using: .utf8),
              let array = try? JSONSerialization.jsonObject(with: data)
                as? [[String: Any]] else {
            return []
        }
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        dateFormatter.locale = Locale(identifier: "en_US_POSIX")
        dateFormatter.calendar = Calendar(identifier: .gregorian)
        let isoFormatter = ISO8601DateFormatter()
        isoFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let isoFormatterNoFrac = ISO8601DateFormatter()
        isoFormatterNoFrac.formatOptions = [.withInternetDateTime]
        return array.compactMap { dict in
            guard let dateStr = dict["date"] as? String,
                  let title = dict["title"] as? String else { return nil }
            let date = dateFormatter.date(from: String(dateStr.prefix(10)))
                ?? isoFormatter.date(from: dateStr)
                ?? isoFormatterNoFrac.date(from: dateStr)
            guard let parsedDate = date else { return nil }
            let isAnniversary = dict["isAnniversary"] as? Bool ?? false
            let eventType = dict["eventType"] as? String ?? "schedule"
            let rawColor = (dict["color"] as? String)?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let color = (rawColor?.isEmpty == false ? rawColor! : nil)
                ?? CalendarEventData.defaultColor(
                    eventType: eventType,
                    isAnniversary: isAnniversary
                )
            return CalendarEventData(
                date: parsedDate,
                title: title,
                color: color,
                isAnniversary: isAnniversary,
                eventType: eventType,
                owner: (dict["owner"] as? String) ?? ownerFromServer(dict, eventType: eventType, isAnniversary: isAnniversary)
            )
        }
    }

    /// Calculate next anniversary from start date (matches Dart logic)
    private static func calcNextAnniversary(startDate: Date, now: Date) -> (name: String, daysLeft: Int)? {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)

        // Check predefined milestones first
        let milestones = [100, 200, 300, 365, 500, 700, 730, 1000, 1095, 1461]
        for days in milestones {
            guard let date = calendar.date(byAdding: .day, value: days - 1, to: startDate) else { continue }
            let milestoneDay = calendar.startOfDay(for: date)
            if milestoneDay > today {
                let daysLeft = calendar.dateComponents([.day], from: today, to: milestoneDay).day ?? 0
                return (name: "\(days)일", daysLeft: daysLeft)
            }
        }

        // Fall back to annual anniversary
        let startComps = calendar.dateComponents([.month, .day], from: startDate)
        var year = calendar.component(.year, from: now) - calendar.component(.year, from: startDate)
        if let thisYearAnniv = calendar.date(from: DateComponents(
            year: calendar.component(.year, from: now),
            month: startComps.month,
            day: startComps.day
        )), calendar.startOfDay(for: thisYearAnniv) <= today {
            year += 1
        }
        if let nextAnniv = calendar.date(from: DateComponents(
            year: calendar.component(.year, from: startDate) + year,
            month: startComps.month,
            day: startComps.day
        )) {
            let daysLeft = calendar.dateComponents([.day], from: today, to: calendar.startOfDay(for: nextAnniv)).day ?? 0
            return (name: "\(year)주년", daysLeft: daysLeft)
        }

        return nil
    }
}

// MARK: - 사진 배경

/// 앱이 App Group 에 넣어 둔 배경 사진. 없으면 두 사람의 색.
struct PhotoBackground: View {
    var small = false
    private var defaults: UserDefaults? { UserDefaults(suiteName: "group.com.jiny.hmlove") }

    var body: some View {
        let path = (small ? defaults?.string(forKey: "widgetPhotoSmall") : nil)
            ?? defaults?.string(forKey: "widgetPhoto")
        let alignY = CGFloat(defaults?.double(forKey: "widgetPhotoAlignY") ?? 0)
        GeometryReader { geo in
            ZStack {
                if let path = path, let image = UIImage(contentsOfFile: path), image.size.width > 0 {
                    let scale = max(geo.size.width / image.size.width, geo.size.height / image.size.height)
                    let w = image.size.width * scale
                    let h = image.size.height * scale
                    Image(uiImage: image)
                        .resizable()
                        .frame(width: w, height: h)
                        .position(x: geo.size.width / 2,
                                  y: h / 2 - (h - geo.size.height) * (alignY + 1) / 2)
                } else {
                    LinearGradient(colors: [WidgetPalette.me, WidgetPalette.you],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                }
                LinearGradient(
                    stops: [.init(color: .black.opacity(0.3), location: 0),
                            .init(color: .clear, location: 0.3),
                            .init(color: .black.opacity(0.65), location: 1)],
                    startPoint: .top, endPoint: .bottom)
            }
        }
        .clipped()
    }
}

/// 사진 위에 얹는 두 사람의 기분 얼굴. 테두리가 사람의 색.
struct FaceRings: View {
    let data: CoupleData
    var size: CGFloat = 34

    var body: some View {
        HStack(spacing: -size * 0.28) {
            ring(data.myMoodKey, WidgetPalette.me)
            ring(data.partnerMoodKey, WidgetPalette.you)
        }
    }

    private func ring(_ mood: String?, _ color: Color) -> some View {
        MoodFaceView(moodKey: mood, size: size - 6)
            .padding(3)
            .background(Circle().fill(color))
    }
}

private extension View {
    /// 사진 위 흰 글자.
    func onPhoto() -> some View {
        foregroundColor(.white).shadow(color: .black.opacity(0.45), radius: 3, y: 1)
    }
}

// MARK: - Small Widget (D-Day)

struct SmallWidgetView: View {
    let data: CoupleData

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            FaceRings(data: data)
            Spacer(minLength: 0)
            Text("\(data.daysTogether)일")
                .font(.system(size: 34, weight: .bold))
                .onPhoto()
            if let name = data.nextAnniversaryName,
               let daysLeft = data.nextAnniversaryDaysLeft {
                Text("\(name)까지 D-\(daysLeft)")
                    .font(.system(size: 11, weight: .semibold))
                    .onPhoto()
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

// MARK: - Medium Widget (D-Day + Mood + Schedule)

struct MediumWidgetView: View {
    let data: CoupleData
    var pokeSent = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                Text(data.todaySchedule)
                    .font(.system(size: 12, weight: .semibold))
                    .onPhoto()
                Spacer(minLength: 8)
                FaceRings(data: data, size: 36)
            }
            Spacer(minLength: 0)
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("\(data.displayMyName) · \(data.displayPartnerName)")
                        .font(.system(size: 13, weight: .semibold))
                        .onPhoto()
                    Text("\(data.daysTogether)일")
                        .font(.system(size: 38, weight: .bold))
                        .onPhoto()
                    if let name = data.nextAnniversaryName,
                       let daysLeft = data.nextAnniversaryDaysLeft {
                        Text("\(name)까지 D-\(daysLeft)")
                            .font(.system(size: 11, weight: .semibold))
                            .onPhoto()
                    }
                }
                Spacer(minLength: 8)
                PokeButton(sent: pokeSent)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}


// MARK: - Large Widget (Calendar)

struct LargeWidgetView: View {
    let data: CoupleData

    private let calendar = Calendar(identifier: .gregorian)
    private let weekdaySymbols = ["일", "월", "화", "수", "목", "금", "토"]
    private var theme: CalendarWidgetTheme { data.calendarTheme }

    private var displayDate: Date {
        if !data.calendarYearMonth.isEmpty {
            let formatter = DateFormatter()
            formatter.dateFormat = "yyyy-MM"
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.calendar = Calendar(identifier: .gregorian)
            if let date = formatter.date(from: data.calendarYearMonth) {
                return date
            }
        }
        return Date()
    }

    private var yearMonthText: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy년 M월"
        formatter.locale = Locale(identifier: "ko_KR")
        formatter.calendar = Calendar(identifier: .gregorian)
        return formatter.string(from: displayDate)
    }

    private var calendarDays: [CalendarDay] {
        let components = calendar.dateComponents([.year, .month], from: displayDate)
        guard let firstOfMonth = calendar.date(from: components),
              let range = calendar.range(of: .day, in: .month, for: firstOfMonth) else {
            return []
        }

        let firstWeekday = calendar.component(.weekday, from: firstOfMonth) - 1 // 0=Sun

        // Previous month days
        var days: [CalendarDay] = []
        if firstWeekday > 0 {
            let prevMonth = calendar.date(byAdding: .month, value: -1, to: firstOfMonth)!
            let prevRange = calendar.range(of: .day, in: .month, for: prevMonth)!
            let prevLastDay = prevRange.upperBound - 1
            for i in 0..<firstWeekday {
                let day = prevLastDay - firstWeekday + 1 + i
                let date = calendar.date(from: DateComponents(
                    year: calendar.component(.year, from: prevMonth),
                    month: calendar.component(.month, from: prevMonth),
                    day: day
                ))!
                days.append(CalendarDay(day: day, date: date, isCurrentMonth: false))
            }
        }

        // Current month days
        for day in range {
            let date = calendar.date(from: DateComponents(
                year: components.year, month: components.month, day: day
            ))!
            days.append(CalendarDay(day: day, date: date, isCurrentMonth: true))
        }

        // Next month days to fill 6 rows
        let remaining = 42 - days.count
        if remaining > 0 {
            let nextMonth = calendar.date(byAdding: .month, value: 1, to: firstOfMonth)!
            for day in 1...remaining {
                let date = calendar.date(from: DateComponents(
                    year: calendar.component(.year, from: nextMonth),
                    month: calendar.component(.month, from: nextMonth),
                    day: day
                ))!
                days.append(CalendarDay(day: day, date: date, isCurrentMonth: false))
            }
        }

        return days
    }

    private func eventsForDate(_ date: Date) -> [CalendarEventData] {
        data.calendarEvents
            .filter { calendar.isDate($0.date, inSameDayAs: date) }
            .sorted { $0.sortPriority < $1.sortPriority }
    }

    private func isToday(_ date: Date) -> Bool {
        calendar.isDateInToday(date)
    }

    private static let holidayKeyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = Calendar(identifier: .gregorian)
        return f
    }()

    private func holidayTitle(for date: Date) -> String? {
        guard !data.holidayTitles.isEmpty else { return nil }
        return data.holidayTitles[Self.holidayKeyFormatter.string(from: date)]
    }

    @ViewBuilder
    private var monthHeader: some View {
        if #available(iOS 17.0, *) {
            HStack(spacing: 0) {
                Button(intent: PrevMonthIntent()) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(theme.primary)
                        .frame(width: 26, height: 22)
                        .background(Circle().fill(theme.card).frame(width: 24, height: 24))
                }
                .buttonStyle(.plain)

                Spacer(minLength: 6)

                Text(yearMonthText)
                    .font(.system(size: 14, weight: .heavy, design: .default))
                    .foregroundColor(theme.textPrimary)

                Spacer(minLength: 6)

                Button(intent: TodayMonthIntent()) {
                    Text("오늘")
                        .font(.system(size: 10, weight: .heavy, design: .default))
                        .foregroundColor(theme.primary)
                        .padding(.horizontal, 8)
                        .frame(height: 22)
                        .background(Circle().fill(theme.card).frame(width: 24, height: 24))
                }
                .buttonStyle(.plain)
                .padding(.trailing, 4)

                Button(intent: NextMonthIntent()) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(theme.primary)
                        .frame(width: 26, height: 22)
                        .background(Circle().fill(theme.card).frame(width: 24, height: 24))
                }
                .buttonStyle(.plain)
            }
        } else {
            Text(yearMonthText)
                .font(.system(size: 14, weight: .heavy, design: .default))
                .foregroundColor(theme.textPrimary)
        }
    }

    var body: some View {
        calendarContent
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
    }

    private var calendarContent: some View {
        VStack(spacing: 0) {
            // Top bar: couple name + D-Day
            HStack {
                HStack(spacing: 4) {
                    Circle().fill(WidgetPalette.me).frame(width: 7, height: 7)
                    Text(data.displayMyName)
                    Circle().fill(WidgetPalette.you).frame(width: 7, height: 7)
                        .padding(.leading, 4)
                    Text(data.displayPartnerName)
                }
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(theme.textPrimary)
                .lineLimit(1)
                Spacer()
                if let name = data.nextAnniversaryName,
                   let daysLeft = data.nextAnniversaryDaysLeft {
                    Text("\(name) D-\(daysLeft)")
                        .font(.system(size: 10, weight: .semibold, design: .default))
                        .foregroundColor(theme.textSecondary)
                        .padding(.trailing, 4)
                }
                Text("\(data.daysTogether)일")
                    .font(.system(size: 12, weight: .heavy, design: .default))
                    .foregroundColor(theme.textPrimary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(theme.card))
            }
            .padding(.horizontal, 14)
            .padding(.top, 13)
            .padding(.bottom, 4)

            // Month header with prev / title / today / next navigation
            monthHeader
                .padding(.horizontal, 10)
                .padding(.bottom, 3)

            // Weekday headers
            HStack(spacing: 0) {
                ForEach(0..<7, id: \.self) { index in
                    Text(weekdaySymbols[index])
                        .font(.system(size: 11, weight: .bold, design: .default))
                        .foregroundColor(index == 0 ? theme.primary : theme.textSecondary)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 2)

            // Calendar grid 6x7
            let days = calendarDays
            VStack(spacing: 0) {
                ForEach(0..<6, id: \.self) { row in
                    HStack(spacing: 0) {
                        ForEach(0..<7, id: \.self) { col in
                            let index = row * 7 + col
                            if index < days.count {
                                let dayItem = days[index]
                                let dayEvents = dayItem.isCurrentMonth ? Array(eventsForDate(dayItem.date).prefix(5)) : []
                                let today = dayItem.isCurrentMonth && isToday(dayItem.date)
                                let holidayName = dayItem.isCurrentMonth ? holidayTitle(for: dayItem.date) : nil
                                let holiday = holidayName != nil

                                VStack(spacing: 0) {
                                    ZStack {
                                        if today {
                                            Circle()
                                                .fill(theme.textPrimary)
                                                .frame(width: 16, height: 16)
                                        }
                                        Text("\(dayItem.day)")
                                            .font(.system(size: 10, weight: (today || holiday) ? .heavy : .medium, design: .default))
                                            .foregroundColor(
                                                today ? theme.background :
                                                !dayItem.isCurrentMonth ? theme.textSecondary.opacity(0.55) :
                                                holiday ? WidgetPalette.holiday :
                                                col == 0 ? theme.primary :
                                                theme.textPrimary
                                            )
                                    }
                                    .frame(height: 15)

                                    // 휴일명 — 배경 없는 빨간 텍스트 (일정보다 위)
                                    if let name = holidayName {
                                        Text(name)
                                            .font(.system(size: 6, weight: .bold))
                                            .foregroundColor(WidgetPalette.holiday)
                                            .lineLimit(1)
                                            .truncationMode(.tail)
                                            .padding(.horizontal, 1)
                                            .frame(maxWidth: .infinity, minHeight: 8, maxHeight: 8)
                                    }

                                    ForEach(Array(dayEvents.enumerated()), id: \.offset) { _, event in
                                        Text(event.title)
                                            .font(.system(size: 6, weight: .bold))
                                            .foregroundColor(theme.textPrimary)
                                            .lineLimit(1)
                                            .truncationMode(.tail)
                                            .padding(.horizontal, 1)
                                            .frame(maxWidth: .infinity, minHeight: 8, maxHeight: 8)
                                            .background(
                                                RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                                                    .fill(event.tint.opacity(0.22))
                                            )
                                            .clipped()
                                    }

                                    Spacer(minLength: 0)
                                }
                                .frame(maxWidth: .infinity)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 2)

            Spacer(minLength: 0)
        }
        .padding(.bottom, 4)
    }
}

struct CalendarDay {
    let day: Int
    let date: Date
    let isCurrentMonth: Bool
}

// MARK: - Widget Configuration

@available(iOS 17.0, *)
struct HMLoveWidget: Widget {
    let kind: String = "HMLoveWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: kind,
            intent: HMLoveWidgetConfigurationIntent.self,
            provider: CoupleTimelineProvider()
        ) { entry in
            WidgetContentView(entry: entry)
        }
        .configurationDisplayName("우리연애")
        .description("D-Day와 오늘의 기분을 확인하세요")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

struct WidgetContentView: View {
    @Environment(\.widgetFamily) var family
    let entry: CoupleEntry

    /// 작은·중간 위젯은 사진 배경, 달력은 테마 색.
    @ViewBuilder
    private var background: some View {
        if entry.data.isConnected && family != .systemLarge {
            PhotoBackground(small: family == .systemSmall)
        } else {
            entry.data.calendarTheme.background
        }
    }

    var body: some View {
            if #available(iOS 17.0, *) {
                WidgetView(entry: entry)
                    .containerBackground(for: .widget) { background }
            } else {
                WidgetView(entry: entry)
                    .background(background)
            }
    }
}

// MARK: - Not Connected View

struct NotConnectedView: View {
    var theme: CalendarWidgetTheme = .defaultTheme

    var body: some View {
        VStack(spacing: 6) {
            PairMark(size: 34)
            Text("우리연애")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(theme.textPrimary)
            Text("앱에서 로그인하고\n커플을 연결해 주세요")
                .font(.system(size: 11))
                .foregroundColor(theme.textSecondary)
                .multilineTextAlignment(.center)
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct WidgetView: View {
    @Environment(\.widgetFamily) var family
    let entry: CoupleEntry

    var body: some View {
        if !entry.data.isConnected {
            NotConnectedView(theme: entry.data.calendarTheme)
        } else {
            switch family {
            case .systemSmall:
                SmallWidgetView(data: entry.data)
            case .systemMedium:
                MediumWidgetView(data: entry.data, pokeSent: entry.pokeSent)
            case .systemLarge:
                LargeWidgetView(data: entry.data)
                    .widgetURL(URL(string: "hmlove://calendar?homeWidget=true"))
            default:
                MediumWidgetView(data: entry.data, pokeSent: entry.pokeSent)
            }
        }
    }
}

// MARK: - Color Extension

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: .alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let r, g, b: UInt64
        (r, g, b) = (int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: 1
        )
    }
}
