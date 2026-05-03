import SwiftUI

struct FeatureHubView: View {
    let selectedTheme: AppTheme
    let onThemeSelected: (AppTheme) -> Void
    let onSelect: (AppRoute) -> Void

    var body: some View {
        ZStack {
            hubBackground
            VStack(spacing: 32) {
                VStack(spacing: 8) {
                    Text("LumaCore")
                        .font(.system(size: 36, weight: .bold, design: .rounded))
                    Text("Choose a tool")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 32)

                HStack(spacing: 10) {
                    Text("Theme")
                        .font(.title3.weight(.semibold))
                    ForEach(AppTheme.allCases) { theme in
                        Button(theme.title) {
                            onThemeSelected(theme)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(theme == selectedTheme ? theme.tint : .secondary.opacity(0.35))
                        .foregroundStyle(theme == selectedTheme ? .white : .primary)
                    }
                }

                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 280), spacing: 20, alignment: .top)],
                    spacing: 20
                ) {
                    hubCard(
                        title: "Analysis",
                        subtitle: "Playback, markers, performance readouts, and project files.",
                        symbol: "waveform.path.ecg",
                        route: .analysis
                    )
                    hubCard(
                        title: "To GIF",
                        subtitle: "Turn part of a video into an animated GIF.",
                        symbol: "photo.on.rectangle.angled",
                        route: .gifExport
                    )
                    hubCard(
                        title: "Trim & Join",
                        subtitle: "Export a time range or stitch clips end-to-end.",
                        symbol: "scissors",
                        route: .trimJoin
                    )
                }
                .padding(.horizontal, 36)

                Spacer(minLength: 24)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var hubBackground: some View {
        LinearGradient(
            colors: [
                selectedTheme.hubGradientTop,
                selectedTheme.hubGradientBottom
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
    }

    @ViewBuilder
    private func hubCard(title: String, subtitle: String, symbol: String, route: AppRoute) -> some View {
        Button {
            onSelect(route)
        } label: {
            VStack(alignment: .leading, spacing: 14) {
                Image(systemName: symbol)
                    .font(.system(size: 40))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(Color.accentColor)
                Text(title)
                    .font(.system(size: 34, weight: .semibold))
                    .fontWeight(.semibold)
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(24)
            .background {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(.background)
                    .shadow(color: .black.opacity(0.07), radius: 16, y: 6)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.06), lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    FeatureHubView(
        selectedTheme: .sunset,
        onThemeSelected: { _ in },
        onSelect: { _ in }
    )
        .frame(width: 900, height: 600)
}
