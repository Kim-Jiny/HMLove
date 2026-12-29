//
//  WidgetPaperKit.swift
//  HMLoveWidget
//
//  위젯 공용 조각. 윤곽선·그림자 없이, 두 사람의 색을 옅게 깐 면으로 그린다.
//
import SwiftUI
import AppIntents

extension CoupleData {
    var displayMyName: String { myName.isEmpty ? "나" : myName }
    var displayPartnerName: String { partnerName.isEmpty ? "상대방" : partnerName }
}

/// 살짝 겹친 두 원. 앱의 표식과 같다.
struct PairMark: View {
    var size: CGFloat = 36

    var body: some View {
        HStack(spacing: -size * 0.28) {
            Circle().fill(WidgetPalette.me.opacity(0.9))
            Circle().fill(WidgetPalette.you.opacity(0.82))
        }
        .frame(width: size * 1.72, height: size)
    }
}

/// 앱 '오늘' 화면의 두 원: 사람의 색 원 안에 기분 얼굴(과 이름).
struct PairOrbs: View {
    let data: CoupleData
    var diameter: CGFloat = 74
    var showsName = true

    var body: some View {
        HStack(spacing: -diameter * 0.14) {
            orb(data.myMoodKey, data.displayMyName, WidgetPalette.me)
            orb(data.partnerMoodKey, data.displayPartnerName, WidgetPalette.you)
        }
    }

    private func orb(_ mood: String?, _ name: String, _ color: Color) -> some View {
        ZStack {
            Circle().fill(WidgetPalette.soft(color))
            VStack(spacing: 3) {
                MoodFaceView(moodKey: mood, size: diameter * (showsName ? 0.46 : 0.66))
                if showsName {
                    Text(name)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(WidgetPalette.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: diameter * 0.8)
                }
            }
        }
        .frame(width: diameter, height: diameter)
    }
}

// MARK: - 콕 (보고싶어)

@available(iOS 17.0, *)
struct PokeIntent: AppIntent {
    static var title: LocalizedStringResource = "보고싶어 콕"
    static var description = IntentDescription("상대에게 '보고싶어' 콕을 보냅니다.")

    func perform() async throws -> some IntentResult {
        guard let defaults = UserDefaults(suiteName: "group.com.jiny.hmlove"),
              let token = defaults.string(forKey: "authToken"),
              let baseUrl = defaults.string(forKey: "apiBaseUrl"),
              let url = URL(string: "\(baseUrl)/poke") else {
            return .result()
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 8
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = #"{"kind":"miss"}"#.data(using: .utf8)
        _ = try? await URLSession.shared.data(for: request)
        return .result()
    }
}

/// '보고 싶어' 버튼. iOS 17+ 에서는 누르면 바로 콕이 간다.
struct PokeButton: View {
    var body: some View {
        if #available(iOS 17.0, *) {
            Button(intent: PokeIntent()) {
                HStack(spacing: 4) {
                    Image(systemName: "heart.fill").font(.system(size: 9))
                    Text("보고 싶어").font(.system(size: 11, weight: .bold))
                }
                .foregroundColor(WidgetPalette.onPrimary)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Capsule().fill(WidgetPalette.you))
            }
            .buttonStyle(.plain)
        }
    }
}
