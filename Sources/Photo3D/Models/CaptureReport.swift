//
//  CaptureReport.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

/// How a capture went.
public struct CaptureReport: Sendable, Equatable, Codable {
    /// How many photos there were.
    public let photos: Int
    /// How many of them were worked into the model.
    public let placed: Int
    /// What was wrong with those that could not be read.
    public let skipped: [String]
}
