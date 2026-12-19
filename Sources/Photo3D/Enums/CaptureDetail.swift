//
//  CaptureDetail.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

/// How fine a model Object Capture makes. Finer is slower and heavier.
public enum CaptureDetail: String, CaseIterable, Sendable {
    /// A quick look, to see whether the photos worked.
    case preview
    /// For phones, AR and the web.
    case reduced
    /// The everyday choice.
    case medium
    /// For close-ups.
    case full
    /// Everything it found, for editing elsewhere.
    case raw
}
