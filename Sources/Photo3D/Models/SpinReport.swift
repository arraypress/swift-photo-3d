//
//  SpinReport.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

/// What was measured on the way to a turned model, and how well it fits.
public struct SpinReport: Sendable, Equatable, Codable {
    /// The model's height, in metres.
    public let height: Double
    /// Its widest diameter, in metres.
    public let diameter: Double
    /// How much of the photo's outline and the model's is shared, 0…1.
    public let outlineMatch: Double
    /// The share of rows where one side sticks out further than the other:
    /// a handle, or an object that is not round.
    public let lopsided: Double
    /// The camera's downward tilt used, in degrees.
    public let pitchDegrees: Double
    /// How far off a flat, round base the bottom edge is, as a share of the
    /// base's radius. `nil` when the tilt was given, not measured.
    public let baseError: Double?
    /// The 35 mm-equivalent focal length used.
    public let focalLength35mm: Double
    /// Whether that focal length was read or given, rather than assumed.
    public let focalLengthKnown: Bool
    /// How far the object leaned in the photo, in degrees, now taken out.
    public let leanDegrees: Double
    /// The model's triangle count.
    public let triangles: Int
}
