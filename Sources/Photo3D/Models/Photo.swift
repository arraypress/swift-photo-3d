//
//  Photo.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

/// A photo read from disk, with what it says about its lens.
public struct Photo: Sendable, Equatable {
    /// The upright pixels.
    public let image: PixelImage
    /// The lens's 35 mm-equivalent focal length, when the file records it.
    public let focalLength35mm: Double?

    public init(image: PixelImage, focalLength35mm: Double?) {
        self.image = image
        self.focalLength35mm = focalLength35mm
    }
}
