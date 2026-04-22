//
//  ThumbnailItem.swift
//  LumaCore
//
//  Created by Aman Dhillon on 2026-04-04.
//

import Foundation
import AppKit

struct ThumbnailItem: Identifiable {
    let id: UUID = UUID()
    let timeSeconds: Double
    let timeText: String
    let image: NSImage
}
