import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct EmptyPlayerView: View {
    @ObservedObject var session: VideoSessionManager
    @State private var isImporterPresented = false
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color.accentColor.opacity(0.14),
                    Color(nsColor: .controlBackgroundColor).opacity(0.95)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            VStack(spacing: 16) {
                Spacer()

                Text("Import Video")
                    .font(.title2)
                    .fontWeight(.semibold)

                Text("Click to browse files")
                    .foregroundStyle(.secondary)

                Button("Browse Files") {
                    isImporterPresented = true
                }
                .buttonStyle(.borderedProminent)

                Spacer()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .fileImporter(
            isPresented: $isImporterPresented,
            allowedContentTypes: [.movie]
        ) { result in
            switch result {
            case .success(let url):
                session.loadVideo(from: url)
                print("Selected file:", url)

            case .failure(let error):
                session.errorMessage = error.localizedDescription
                print("Failed to import file:", error.localizedDescription)
            }
        }
    }
}

#Preview {
    EmptyPlayerView(session: VideoSessionManager())
}
