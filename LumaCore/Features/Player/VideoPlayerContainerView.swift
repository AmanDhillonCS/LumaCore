//
//  VideoPlayerContainerView.swift
//  LumaCore
//
//  Created by Aman Dhillon on 2026-04-04.
//

import SwiftUI
import AVKit

struct VideoPlayerContainerView: NSViewRepresentable {
    let player: AVPlayer

    func makeNSView(context: Context) -> AVPlayerView {
        let playerView = AVPlayerView()
        playerView.player = player
        playerView.controlsStyle = .none
        playerView.showsSharingServiceButton = false
        playerView.showsFrameSteppingButtons = false
        playerView.showsFullScreenToggleButton = false
        return playerView
    }

    func updateNSView(_ nsView: AVPlayerView, context: Context) {
        nsView.player = player
    }
}

#Preview {
    VideoPlayerContainerView(player: AVPlayer())
}
