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

// MARK: - 콕 (보고싶어)

@available(iOS 17.0, *)
struct PokeIntent: AppIntent {
    static var title: LocalizedStringResource = "보고싶어 콕"
    static var description = IntentDescription("상대에게 '보고싶어' 콕을 보냅니다.")

    /// 한 번 보내면 이 시간 동안은 다시 보내지 않는다.
    static let cooldown: TimeInterval = 60
    static let sentAtKey = "widgetPokeSentAt"

    static var coolingDownUntil: Date? {
        let sentAt = UserDefaults(suiteName: "group.com.jiny.hmlove")?.double(forKey: sentAtKey) ?? 0
        let until = Date(timeIntervalSince1970: sentAt + cooldown)
        return sentAt > 0 && until > Date() ? until : nil
    }

    func perform() async throws -> some IntentResult {
        guard PokeIntent.coolingDownUntil == nil,
              let defaults = UserDefaults(suiteName: "group.com.jiny.hmlove"),
              let token = defaults.string(forKey: "authToken"),
              let baseUrl = defaults.string(forKey: "apiBaseUrl"),
              let url = URL(string: "\(baseUrl)/poke") else {
            return .result()
        }
        defaults.set(Date().timeIntervalSince1970, forKey: PokeIntent.sentAtKey)
        var status = await PokeIntent.send(url: url, token: token)
        // access token 은 1시간이면 만료되므로 한 번 갱신하고 다시 보낸다.
        if status == 401 || status == 403 {
            let newToken: String? = await withCheckedContinuation { continuation in
                DoodleWidgetTokenRefresher.refresh(defaults: defaults, baseUrl: baseUrl) {
                    continuation.resume(returning: $0)
                }
            }
            if let newToken = newToken {
                status = await PokeIntent.send(url: url, token: newToken)
            }
        }
        if !(200..<300).contains(status) {
            defaults.removeObject(forKey: PokeIntent.sentAtKey)
        }
        return .result()
    }

    /// 콕을 보내고 응답 코드를 돌려준다. 연결에 실패하면 0.
    private static func send(url: URL, token: String) async -> Int {
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 8
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = #"{"kind":"miss"}"#.data(using: .utf8)
        let response = try? await URLSession.shared.data(for: request).1 as? HTTPURLResponse
        return response?.statusCode ?? 0
    }
}

/// '보고 싶어' 버튼. iOS 17+ 에서는 누르면 바로 콕이 간다.
struct PokeButton: View {
    var sent = false

    var body: some View {
        if #available(iOS 17.0, *) {
            Button(intent: PokeIntent()) {
                HStack(spacing: 4) {
                    Image(systemName: sent ? "checkmark" : "heart.fill")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(WidgetPalette.you)
                    Text(sent ? "보냈어요" : "보고 싶어")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(Color(hex: "18171D"))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Capsule().fill(Color.white.opacity(sent ? 0.7 : 1)))
                // 눌러서 보내는 동안 흐려진다.
                .invalidatableContent()
            }
            .buttonStyle(.plain)
        }
    }
}
