//
//  ThumbnailStripView.swift
//  LumaCore
//
//  Created by Aman Dhillon on 2026-04-04.
//

import SwiftUI

struct ThumbnailStripView: View {
    let thumbnails: [ThumbnailItem]
    let onSelect: (Double) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: true) {
            HStack(alignment: .top, spacing: 12) {
                ForEach(thumbnails) { thumbnail in
                    Button {
                        onSelect(thumbnail.timeSeconds)
                    } label: {
                        VStack(spacing: 6) {
                            Image(nsImage: thumbnail.image)
                                .resizable()
                                .scaledToFit()
                                .frame(width: 140, height: 80)
                                .clipShape(RoundedRectangle(cornerRadius: 8))

                            Text(thumbnail.timeText)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .buttonStyle(.plain)
                    .help("Seek to \(thumbnail.timeText)")
                }
            }
            .padding()
        }
    }
}

#Preview {
    ThumbnailStripView(thumbnails: [], onSelect: { _ in })
}
