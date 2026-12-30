import DictationKit
import SwiftUI

extension SpeechLanguage {
    var example: String {
        switch self {
        case .automatic: "Проверь pull request и пришли мне ссылку."
        case .keyboard: "Speak in the language of your keyboard."
        case .english: "Review the pull request and send me a link."
        case .russian: "Проверь изменения и пришли мне ссылку."
        case .ukrainian: "Перевір зміни й надішли мені посилання."
        }
    }

    var exampleLabel: String { self == .automatic ? "EN + RU" : name }
}

struct SetupWelcome: View {
    let tinyASRBytes: Int64?
    let selectSpeech: (SpeechEngine, SpeechLanguage) -> Void
    @State private var language = SpeechLanguage.automatic
    @State private var replay = 0
    @State private var count = 0
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.colorScheme) private var scheme
    private var words: [Substring] { language.example.split(separator: " ") }
    private var visible: Int { reduced ? words.count : count }
    private var accent: Color { scheme == .light ? GuideColor.berry : .orange }

    var body: some View {
        VStack(spacing: 0) {
            WelcomeWave(progress: min(1, Double(visible) / Double(words.count)))
                .frame(height: 134)
                .padding(.bottom, 8)
                .accessibilityHidden(true)
            Text("Talk Dirty to Me")
                .font(.system(size: 46, weight: .bold, design: .rounded))
                .accessibilityAddTraits(.isHeader)
            Text("Dictate in English, Russian or Ukrainian on your Mac.")
                .font(.system(size: 17))
                .foregroundStyle(GuideColor.detail)
                .padding(.top, 4)
            example
                .padding(.top, 30)
            controls
                .padding(.top, 17)
            modelChoices
                .padding(.top, 18)
        }
        .multilineTextAlignment(.center)
        .task(id: replay) {
            count = 1
            guard !reduced else { return }
            do {
                for position in 2...words.count {
                    try await Task.sleep(for: .milliseconds(245))
                    count = position
                }
            } catch {
                if !Task.isCancelled { count = words.count }
            }
        }
    }

    private var example: some View {
        var value = AttributedString()
        for (index, word) in words.enumerated() {
            var part = AttributedString((index == 0 ? "" : " ") + String(word))
            if index >= visible {
                part.foregroundColor = .clear
            } else if language == .automatic && (word == "pull" || word == "request") {
                part.foregroundColor = accent
            }
            value.append(part)
        }
        return Text(value)
            .font(.system(size: 24, weight: .medium, design: .rounded))
            .multilineTextAlignment(.center)
            .frame(minHeight: 35)
            .accessibilityLabel("Example. \(language.example)")
    }

    private var modelChoices: some View {
        HStack(spacing: 24) {
            if language == .ukrainian {
                Button("Set up Ukrainian with Whisper", systemImage: "globe.europe.africa") {
                    selectSpeech(.whisper, .ukrainian)
                }
                .accessibilityIdentifier("setup.ukrainian")
            } else {
                Button("Set up English + Russian with GigaAM", systemImage: "globe.europe.africa") {
                    selectSpeech(.gigaam, .automatic)
                }
                .accessibilityIdentifier("setup.bilingual")
            }
            if language.code != nil {
                Button {
                    selectSpeech(.tinyASR, language)
                } label: {
                    let size = tinyASRBytes.map {
                        " · " + ByteCountFormatter.string(fromByteCount: $0, countStyle: .file)
                    }
                    Label("\(language.name) with TinyASR\(size ?? "")", systemImage: "waveform")
                }
                .accessibilityIdentifier("setup.tinyasr")
            }
        }
        .fontWeight(.medium)
        .buttonStyle(.plain)
        .foregroundStyle(accent)
        .help("Review the model and its download on the next step.")
    }

    private var controls: some View {
        HStack(spacing: 12) {
            Text("Example").font(.callout.weight(.medium)).foregroundStyle(GuideColor.detail)
            Picker("Example language", selection: $language) {
                ForEach([SpeechLanguage.english, .russian, .automatic, .ukrainian]) { item in
                    Text(item.exampleLabel).tag(item)
                }
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            .frame(width: 342)
            .onChange(of: language) { _, _ in replay += 1 }
            .accessibilityIdentifier("setup.languageExample")
            if !reduced {
                Button {
                    replay += 1
                } label: {
                    Label("Replay", systemImage: "arrow.counterclockwise")
                }
                .accessibilityLabel("Replay typing example")
                .accessibilityIdentifier("setup.replay")
            }
        }
    }
}

private struct WelcomeWave: View {
    let progress: Double
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        ZStack {
            VoiceBars(progress: progress)
                .animation(reduced ? nil : .linear(duration: 0.24), value: progress)
            Circle()
                .fill(
                    LinearGradient(
                        colors: [Color.orange, GuideColor.coral, GuideColor.pink],
                        startPoint: .topLeading, endPoint: .bottomTrailing)
                )
                .overlay(
                    Circle().strokeBorder(
                        LinearGradient(colors: [.white.opacity(0.6), .clear], startPoint: .top, endPoint: .bottom),
                        lineWidth: 1.4)
                )
                .frame(width: 90, height: 90)
                .shadow(color: GuideColor.pink.opacity(0.25), radius: 14, y: 8)
            HStack(spacing: 5) {
                ForEach([16, 38, 56, 31, 14], id: \.self) { height in
                    Capsule().fill(.white).frame(width: 7.5, height: CGFloat(height))
                }
            }
        }
    }
}

private struct VoiceBars: View, Animatable {
    var progress: Double
    nonisolated var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        Canvas { context, size in
            let center = size.width * 0.5
            let span = max(1, center - 61)
            let count = max(1, Int(span / 7))
            let gradient = GraphicsContext.Shading.linearGradient(
                Gradient(colors: [.orange, GuideColor.coral, GuideColor.pink, .purple]),
                startPoint: .zero, endPoint: CGPoint(x: size.width, y: 0))
            for side in [-1.0, 1.0] {
                for index in 0..<count {
                    let fraction = Double(index) / Double(count)
                    let distance = 59 + span * fraction
                    let position = center + distance * side
                    let cursor = progress * (size.width + 160) - 80
                    let pulse = max(0, 1 - abs(cursor - position) / 115)
                    let envelope = abs(sin(fraction * 8.4 + 0.25 * side)) * (1 - fraction)
                    let bar = abs(cos(fraction * 46.3 + side * 1.2))
                    let level = envelope * (0.47 + 0.53 * bar) * (0.87 + 0.38 * pulse)
                    let height = min(size.height, 4 + size.height * level)
                    let rect = CGRect(x: position - 2, y: (size.height - height) * 0.5, width: 4, height: height)
                    context.opacity = (1 - fraction * 0.72) * (position > cursor ? 0.58 : 1)
                    context.fill(Path(roundedRect: rect, cornerRadius: 2), with: gradient)
                }
            }
        }
    }
}
