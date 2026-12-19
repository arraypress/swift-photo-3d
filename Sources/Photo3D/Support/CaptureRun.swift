//
//  CaptureRun.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

import Foundation
import RealityKit

/// Follows a session's output through one or more rounds of requests.
final class CaptureRun {
    private let onEvent: @Sendable (CaptureEvent) -> Void
    private(set) var box: BoundingBox?
    private(set) var placed = 0
    private(set) var skipped: [String] = []

    init(onEvent: @escaping @Sendable (CaptureEvent) -> Void) { self.onEvent = onEvent }

    /// Runs requests to the end, reporting progress within `share` of the whole.
    func process(_ requests: [PhotogrammetrySession.Request], in session: PhotogrammetrySession, share: ClosedRange<Double>) async throws {
        do { try session.process(requests: requests) } catch { throw Photo3DError.captureFailed(PhotoCapture.reason(error)) }
        var failure: String?
        for try await output in session.outputs {
            if Task.isCancelled { session.cancel() }
            switch output {
            case .requestProgress(_, let fraction):
                onEvent(.progress(share.lowerBound + fraction * (share.upperBound - share.lowerBound)))
            case .requestComplete(_, .bounds(let found)): box = found
            case .requestComplete(_, .poses(let poses)): placed = poses.posesBySample.count
            case .requestError(_, let error): failure = failure ?? PhotoCapture.reason(error)
            case .invalidSample(let id, let why): skip("photo \(id + 1): \(why)")
            case .skippedSample(let id): skip("photo \(id + 1) could not be used")
            case .processingCancelled: throw CancellationError()
            case .processingComplete:
                if let failure { throw Photo3DError.captureFailed(failure) }
                return
            default: break
            }
        }
        throw Photo3DError.captureFailed(failure ?? "it stopped early")
    }

    private func skip(_ why: String) {
        skipped.append(why)
        onEvent(.skipped(why))
    }
}
