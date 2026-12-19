//
//  Photo3DError.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

import Foundation

/// What can stop a model being made.
public enum Photo3DError: Error, Sendable, Equatable, LocalizedError {
    /// The file is missing, or is not a picture, a video or a model.
    case unreadable(String)
    /// The cutout holds nothing, or too little, to measure.
    case noObject(String)
    /// This Mac cannot run Object Capture.
    case captureUnsupported
    /// Too few usable photos for Object Capture.
    case tooFewPhotos(found: Int, needed: Int)
    /// Object Capture gave up, with its own reason.
    case captureFailed(String)
    /// The model could not be written.
    case unwritable(String)

    public var errorDescription: String? {
        switch self {
        case .unreadable(let what): "Can't read \(what)"
        case .noObject(let why): why
        case .captureUnsupported: "This Mac can't run Object Capture"
        case .tooFewPhotos(let found, let needed): "Only \(found) usable photo\(found == 1 ? "" : "s"); Object Capture needs at least \(needed)"
        case .captureFailed(let why): "Object Capture failed: \(why)"
        case .unwritable(let what): "Can't write \(what)"
        }
    }
}
