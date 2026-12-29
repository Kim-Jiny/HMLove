//
//  MoodFaceView.swift
//  HMLoveWidget
//
//  위젯 공용 색(WidgetPalette)과, 앱의 lib/widgets/cute/mood_face.dart 를 옮긴 기분 얼굴.
//

import SwiftUI
import UIKit

// MARK: - Palette

/// 앱에서 고른 두 사람의 색과 화면 모드를 그대로 따른다.
/// 앱이 App Group 에 넣어 준 값이 없으면 기본 '블루와 코랄'.
enum WidgetPalette {
    private static var defaults: UserDefaults? { UserDefaults(suiteName: "group.com.jiny.hmlove") }

    private static func dynamic(_ light: String, _ dark: String) -> Color {
        switch defaults?.string(forKey: "widgetThemeMode") {
        case "light": return Color(hex: light)
        case "dark": return Color(hex: dark)
        default:
            return Color(UIColor { traits in
                UIColor(Color(hex: traits.userInterfaceStyle == .dark ? dark : light))
            })
        }
    }

    private static func pair(_ name: String, _ light: String, _ dark: String) -> Color {
        dynamic(
            defaults?.string(forKey: "widget\(name)Light") ?? light,
            defaults?.string(forKey: "widget\(name)Dark") ?? dark
        )
    }

    static var me: Color { pair("Me", "3D5FD9", "7C97FF") }
    static var you: Color { pair("You", "D93F5C", "FF7F95") }
    static var us: Color { pair("Us", "7B4DB0", "B58BE8") }

    static var background: Color { dynamic("FFFFFF", "17161B") }
    static var card: Color { dynamic("F3F3F6", "232229") }
    static var textPrimary: Color { dynamic("18171D", "F3F2F6") }
    static var textSecondary: Color { dynamic("6D6B76", "A3A1AD") }
    static var onPrimary: Color { dynamic("FFFFFF", "17161B") }
    static var holiday: Color { dynamic("D32F2F", "FF6B6B") }

    /// 색 면 위에 옅게 까는 사람의 색.
    static func soft(_ c: Color) -> Color { c.opacity(0.14) }
}

// MARK: - Mood key helpers

private let widgetMoodKeys: Set<String> = [
    "happy", "love", "excited", "grateful", "peaceful", "proud",
    "missing", "bored", "sad", "angry", "tired", "stressed"
]

private let widgetEmojiToMoodKey: [String: String] = [
    "😊": "happy", "🥰": "love", "🤩": "excited", "🙏": "grateful",
    "😌": "peaceful", "😎": "proud", "🥺": "missing", "😐": "bored",
    "😢": "sad", "😤": "angry", "😴": "tired", "😩": "stressed"
]

/// 기분 키가 있으면 그대로, 없으면 레거시 이모지에서 역변환. 둘 다 없으면 nil(무표정).
func resolveWidgetMoodKey(key: String?, emoji: String?) -> String? {
    if let key = key, widgetMoodKeys.contains(key) { return key }
    if let emoji = emoji {
        let trimmed = emoji.trimmingCharacters(in: .whitespacesAndNewlines)
        if let mapped = widgetEmojiToMoodKey[trimmed] { return mapped }
    }
    return nil
}

// MARK: - View

private let moodColors: [String: String] = [
    "happy": "FFD666", "love": "FF9DB1", "excited": "FFB27A", "grateful": "A9DFC6",
    "peaceful": "A8D3F5", "proud": "D7C3F5", "missing": "C4C0F2", "bored": "D9D6DE",
    "sad": "9FC3EC", "angry": "FF9A8C", "tired": "D5D1DE", "stressed": "BFD8CF"
]

struct MoodFaceView: View {
    let moodKey: String?
    var size: CGFloat = 48

    var body: some View {
        Canvas { context, canvasSize in
            var ctx = context
            // 앱의 그림과 같은 48×48 좌표로 그린다.
            let scale = min(canvasSize.width, canvasSize.height) / 48
            ctx.scaleBy(x: scale, y: scale)
            drawMoodFace(&ctx, key: moodKey)
        }
        .frame(width: size, height: size)
    }
}

private func drawMoodFace(_ ctx: inout GraphicsContext, key: String?) {
    let ink = GraphicsContext.Shading.color(Color(hex: "2A2630"))
    let style = StrokeStyle(lineWidth: 2.6, lineCap: .round, lineJoin: .round)

    ctx.fill(
        Path(ellipseIn: CGRect(x: 0, y: 0, width: 48, height: 48)),
        with: .color(Color(hex: key.flatMap { moodColors[$0] } ?? "E4E2E8"))
    )

    func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
    func stroke(_ p: Path) { ctx.stroke(p, with: ink, style: style) }
    func curve(_ x1: CGFloat, _ y1: CGFloat, _ cx: CGFloat, _ cy: CGFloat, _ x2: CGFloat) {
        var p = Path()
        p.move(to: pt(x1, y1))
        p.addQuadCurve(to: pt(x2, y1), control: pt(cx, cy))
        stroke(p)
    }
    func poly(_ points: [CGPoint]) {
        var p = Path()
        p.addLines(points)
        stroke(p)
    }
    func dot(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) {
        ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: ink)
    }
    func dotEyes() { dot(17, 21, 2.8); dot(31, 21, 2.8) }
    func arcEyes(up: Bool = true) {
        curve(14, up ? 22 : 20, 17, up ? 17 : 25, 20)
        curve(28, up ? 22 : 20, 31, up ? 17 : 25, 34)
    }
    func flatEyes() {
        poly([pt(14, 21), pt(20, 21)])
        poly([pt(28, 21), pt(34, 21)])
    }
    func heart(_ x: CGFloat) {
        var p = Path()
        p.move(to: pt(x, 25))
        p.addCurve(to: pt(x, 18), control1: pt(x - 9, 19), control2: pt(x - 3, 13))
        p.addCurve(to: pt(x, 25), control1: pt(x + 3, 13), control2: pt(x + 9, 19))
        p.closeSubpath()
        ctx.fill(p, with: ink)
    }

    switch key {
    case "happy":
        arcEyes()
        curve(16, 29, 24, 38, 32)
    case "love":
        heart(17); heart(31)
        curve(18, 31, 24, 36, 30)
    case "excited":
        dotEyes()
        var p = Path()
        p.move(to: pt(16, 28))
        p.addQuadCurve(to: pt(32, 28), control: pt(24, 41))
        p.closeSubpath()
        ctx.fill(p, with: ink)
        stroke(p)
    case "grateful":
        arcEyes(up: false)
        curve(17, 30, 24, 37, 31)
    case "peaceful":
        flatEyes()
        curve(19, 31, 24, 34, 29)
    case "proud":
        arcEyes()
        var p = Path()
        p.move(to: pt(19, 32))
        p.addQuadCurve(to: pt(31, 28), control: pt(27, 35))
        stroke(p)
    case "missing":
        dotEyes()
        curve(20, 32, 24, 29, 28)
    case "bored":
        flatEyes()
        poly([pt(20, 32), pt(28, 32)])
    case "sad":
        dotEyes()
        curve(17, 34, 24, 27, 31)
    case "angry":
        poly([pt(13, 15), pt(21, 18)])
        poly([pt(35, 15), pt(27, 18)])
        dotEyes()
        curve(18, 33, 24, 28, 30)
    case "tired":
        flatEyes()
        dot(24, 32, 3.4)
    case "stressed":
        poly([pt(14, 18), pt(20, 21), pt(14, 24)])
        poly([pt(34, 18), pt(28, 21), pt(34, 24)])
        var p = Path()
        p.move(to: pt(18, 32))
        p.addQuadCurve(to: pt(24, 32), control: pt(21, 29))
        p.addQuadCurve(to: pt(30, 32), control: pt(27, 35))
        stroke(p)
    default:
        dotEyes()
        curve(20, 31, 24, 34, 28)
    }
}
