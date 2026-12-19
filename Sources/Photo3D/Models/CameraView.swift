//
//  CameraView.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

/// Where the photo was taken from, as far as a turned object needs it.
///
/// The object's axis stands one unit in front of the camera; sizes come out
/// in that unit and are scaled afterwards.
public struct CameraView: Sendable, Equatable {
    /// The focal length in pixels.
    public let focal: Double
    /// The row the lens points at: the middle of the uncropped photo.
    public let centreRow: Double
    /// How far down the camera is tilted, in radians.
    public let pitch: Double

    public init(focal: Double, centreRow: Double, pitch: Double) {
        self.focal = focal
        self.centreRow = centreRow
        self.pitch = pitch
    }
}
