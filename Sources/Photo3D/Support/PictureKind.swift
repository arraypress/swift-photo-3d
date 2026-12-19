//
//  PictureKind.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

import Foundation

/// Tells a PNG from a JPEG by its first bytes.
enum PictureKind {
    static func isPNG(_ data: Data) -> Bool { data.starts(with: [0x89, 0x50, 0x4E, 0x47]) }
    static func fileExtension(of data: Data) -> String { isPNG(data) ? "png" : "jpg" }
    static func mediaType(of data: Data) -> String { isPNG(data) ? "image/png" : "image/jpeg" }
}
