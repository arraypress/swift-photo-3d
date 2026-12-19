//
//  PixelImage.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

/// A picture as plain 8-bit sRGB pixels, row by row from the top.
public struct PixelImage: Sendable, Equatable {
    public let width: Int
    public let height: Int
    /// RGBA, straight alpha; `width * height * 4` bytes.
    public let rgba: [UInt8]

    public init(width: Int, height: Int, rgba: [UInt8]) {
        precondition(rgba.count == width * height * 4)
        self.width = width
        self.height = height
        self.rgba = rgba
    }
}
