//
//  ProfilePoint.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

/// One ring of a turned object.
public struct ProfilePoint: Sendable, Equatable {
    /// How far below the camera the ring is.
    public var drop: Double
    /// The ring's radius.
    public var radius: Double

    public init(drop: Double, radius: Double) {
        self.drop = drop
        self.radius = radius
    }
}
