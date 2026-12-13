import SwiftUI

/// Liquid Glass 主题（iOS 26）
struct GlassBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.08, green: 0.11, blue: 0.26),
                    Color(red: 0.17, green: 0.09, blue: 0.33),
                    Color(red: 0.04, green: 0.19, blue: 0.31),
                ],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            Circle().fill(Color(red: 0.30, green: 0.45, blue: 1.0).opacity(0.55))
                .frame(width: 320, height: 320).blur(radius: 90)
                .offset(x: -110, y: -230)
            Circle().fill(Color(red: 0.65, green: 0.30, blue: 1.0).opacity(0.45))
                .frame(width: 300, height: 300).blur(radius: 100)
                .offset(x: 130, y: -60)
            Circle().fill(Color(red: 0.20, green: 0.75, blue: 0.95).opacity(0.40))
                .frame(width: 340, height: 340).blur(radius: 110)
                .offset(x: 40, y: 300)
        }
    }
}

extension View {
    func glassCard(cornerRadius: CGFloat = 26) -> some View {
        self.padding(16)
            .glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
    }

    func glassChip() -> some View {
        self.padding(.horizontal, 12).padding(.vertical, 7)
            .glassEffect(.regular, in: .capsule)
    }
}

/// 主按钮：原生 Liquid Glass
struct GlassPrimaryStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .glassEffect(.regular, in: .capsule)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.snappy(duration: 0.18), value: configuration.isPressed)
    }
}

/// 次级按钮
struct GlassSecondaryStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.medium))
            .foregroundStyle(.white.opacity(0.9))
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .glassEffect(.regular, in: .capsule)
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// 圆形图标按钮
struct GlassCircleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(width: 46, height: 46)
            .glassEffect(.regular, in: .circle)
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}

struct GlassTitle: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 30, weight: .bold, design: .rounded))
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.25), radius: 8, y: 2)
    }
}
