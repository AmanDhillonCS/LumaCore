import SwiftUI
import UniformTypeIdentifiers

struct EmptyPlayerView: View {
    @ObservedObject var session: VideoSessionManager
    @State private var isImporterPresented = false
    var body: some View {
        VStack {
            Spacer()
            
            Image(systemName: "play.circle.fill")
                .font(.system(size: 80))
                .foregroundStyle(.primary)
            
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
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.background)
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
