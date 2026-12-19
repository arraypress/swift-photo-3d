//
//  SpinOptions.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

/// What to know about a round object that its photo does not say.
public struct SpinOptions: Sendable, Equatable {
    /// The object's real height, in metres.
    public var height: Double
    /// The lens's 35 mm-equivalent focal length; `nil` reads the photo's own.
    public var focalLength35mm: Double?
    /// How far down the camera was tilted, in degrees; `nil` measures it
    /// from how far the base bulges.
    public var pitchDegrees: Double?
    /// Make the top part a thin-walled, open shell: a cup, a vase, a lampshade.
    public var open: Bool

    public init(height: Double = 0.2, focalLength35mm: Double? = nil, pitchDegrees: Double? = nil, open: Bool = false) {
        self.height = height
        self.focalLength35mm = focalLength35mm
        self.pitchDegrees = pitchDegrees
        self.open = open
    }
}
