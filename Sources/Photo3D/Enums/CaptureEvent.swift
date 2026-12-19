//
//  CaptureEvent.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

/// News from a capture while it runs.
public enum CaptureEvent: Sendable, Equatable {
    /// How far along it is, 0…1.
    case progress(Double)
    /// A photo that could not be used, and why.
    case skipped(String)
}
