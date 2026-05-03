import SwiftUI

struct EmptyPlayerView: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color.accentColor.opacity(0.1),
                    Color(nsColor: .controlBackgroundColor).opacity(0.92)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            VStack(spacing: 12) {
                Image(systemName: "play.rectangle")
                    .font(.system(size: 40, weight: .ultraLight))
                    .foregroundStyle(.tertiary)
                    .symbolRenderingMode(.hierarchical)

                Text("No video")
                    .font(.title3.weight(.medium))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

#Preview {
    EmptyPlayerView()
        .frame(width: 600, height: 400)
}
