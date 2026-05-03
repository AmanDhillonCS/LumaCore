//
//  ThumbnailStripView.swift
//  LumaCore
//
//  Created by Aman Dhillon on 2026-04-04.
//

import SwiftUI

struct ThumbnailStripView: View {
    let thumbnails: [ThumbnailItem]
    let currentTime: Double
    let frameCount: Int
    let onChangeFrameCount: (Int) -> Void
    let onSelect: (Double) -> Void

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                Text("Frames")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Slider(
                    value: Binding(
                        get: { Double(frameCount) },
                        set: { onChangeFrameCount(Int($0.rounded())) }
                    ),
                    in: 3...24,
                    step: 1
                )
                Text("\(frameCount)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(width: 28, alignment: .trailing)
            }
            .padding(.horizontal, 12)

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
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 8)
                                            .stroke(
                                                isActive(thumbnail) ? Color.accentColor : Color.white.opacity(0.12),
                                                lineWidth: isActive(thumbnail) ? 2 : 1
                                            )
                                    }

                                Text(thumbnail.timeText)
                                    .font(.caption)
                                    .foregroundStyle(isActive(thumbnail) ? .primary : .secondary)
                            }
                        }
                        .buttonStyle(.plain)
                        .help("Seek to \(thumbnail.timeText)")
                    }
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 8)
            }
        }
    }

    private func isActive(_ thumbnail: ThumbnailItem) -> Bool {
        abs(thumbnail.timeSeconds - currentTime) < 1.0
    }
}

#Preview {
    ThumbnailStripView(
        thumbnails: [],
        currentTime: 0,
        frameCount: 6,
        onChangeFrameCount: { _ in },
        onSelect: { _ in }
    )
}
