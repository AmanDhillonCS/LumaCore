import SwiftUI

struct FeatureHubView: View {
    let selectedTheme: AppTheme
    let onThemeSelected: (AppTheme) -> Void
    let onSelect: (AppRoute) -> Void

    private let featureColumns = [
        GridItem(.flexible(), spacing: 20),
        GridItem(.flexible(), spacing: 20),
        GridItem(.flexible(), spacing: 20)
    ]

    private var themeBinding: Binding<AppTheme> {
        Binding(
            get: { selectedTheme },
            set: { onThemeSelected($0) }
        )
    }

    var body: some View {
        ZStack {
            hubBackground
            HStack(alignment: .top, spacing: 0) {
                mainColumn
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                themeSidebar
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var mainColumn: some View {
        VStack(spacing: 32) {
            VStack(spacing: 8) {
                Text("LumaCore")
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                Text("Choose a tool")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 32)

            LazyVGrid(columns: featureColumns, spacing: 20) {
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

    private var themeSidebar: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Theme")
                .font(.headline)
                .foregroundStyle(.secondary)

            Picker("Theme", selection: themeBinding) {
                ForEach(AppTheme.allCases) { theme in
                    Text(theme.title).tag(theme)
                }
            }
            .pickerStyle(.menu)
            .labelsHidden()
            .controlSize(.large)

            Spacer(minLength: 0)
        }
        .padding(.top, 36)
        .padding(.horizontal, 20)
        .padding(.bottom, 24)
        .frame(width: 200, alignment: .leading)
        .frame(maxHeight: .infinity, alignment: .top)
        .background {
            Rectangle()
                .fill(.ultraThinMaterial)
                .opacity(0.55)
        }
        .overlay(alignment: .leading) {
            Rectangle()
                .fill(Color.primary.opacity(0.08))
                .frame(width: 1)
        }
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
                    .foregroundStyle(
                        selectedTheme.tint,
                        selectedTheme.tint.opacity(0.52)
                    )
                Text(title)
                    .font(.system(size: 34, weight: .semibold))
                    .fontWeight(.semibold)
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxWidth: .infinity, minHeight: 220, alignment: .topLeading)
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
