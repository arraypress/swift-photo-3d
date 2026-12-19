//
//  LensMath.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

/// A lens's focal length in pixels.
enum LensMath {

    /// What to assume when the photo does not say: a phone's main camera.
    static let assumed35mm = 26.0

    /// - Parameters:
    ///   - focal35: The 35 mm-equivalent focal length.
    ///   - width: The uncropped photo's width in pixels.
    ///   - height: Its height.
    ///
    /// Goes by the long side, not the diagonal: a phone's 16:9 photo is its
    /// 4:3 one with the short side cropped, and records the same lens.
    static func pixels(focal35: Double, width: Int, height: Int) -> Double {
        let long = Double(max(width, height)), short = Double(min(width, height))
        // A 3:2 frame is 36 mm long; a 4:3 one of the same diagonal, 34.6.
        let frame = abs(long / short - 1.5) < 0.02 ? 36.0 : 34.6
        return focal35 / frame * long
    }
}
