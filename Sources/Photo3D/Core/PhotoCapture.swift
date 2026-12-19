//
//  PhotoCapture.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

import Foundation
import RealityKit

/// A 3D model from many photos of an object, taken from all round it:
/// Apple's Object Capture, which measures the shape and guesses nothing.
public enum PhotoCapture {

    /// Fewer photos than this never make a whole object.
    public static let fewestPhotos = 10

    /// Whether this Mac can run it.
    public static var isSupported: Bool { PhotogrammetrySession.isSupported }

    /// Makes a USDZ from a folder of photos.
    ///
    /// - Parameters:
    ///   - folder: The photos, and nothing else that is a picture.
    ///   - output: The `.usdz` to write; replaced once the new one is whole.
    ///   - options: The detail, and what the photos are like.
    ///   - onEvent: Told of progress and of photos left out.
    /// - Throws: ``Photo3DError``; `CancellationError` when the task is cancelled.
    public static func model(from folder: URL, to output: URL, options: CaptureOptions = CaptureOptions(),
                             onEvent: @escaping @Sendable (CaptureEvent) -> Void = { _ in }) async throws -> CaptureReport {
        guard isSupported else { throw Photo3DError.captureUnsupported }
        let photos = PhotoFolder.photos(in: folder)
        guard photos.count >= fewestPhotos else { throw Photo3DError.tooFewPhotos(found: photos.count, needed: fewestPhotos) }

        var configuration = PhotogrammetrySession.Configuration()
        configuration.sampleOrdering = options.ordered ? .sequential : .unordered
        configuration.featureSensitivity = options.plain ? .high : .normal
        configuration.isObjectMaskingEnabled = options.objectOnly

        // Object Capture will not write over a file, so it writes elsewhere on
        // the same disk, where a run that is killed leaves nothing behind.
        let workshop: URL
        do {
            workshop = try FileManager.default.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: output, create: true)
        } catch {
            throw Photo3DError.unwritable("\(output.path): \(error.localizedDescription)")
        }
        defer { try? FileManager.default.removeItem(at: workshop) }
        let draft = workshop.appendingPathComponent("model.usdz")
        let session: PhotogrammetrySession
        do { session = try PhotogrammetrySession(input: folder, configuration: configuration) } catch { throw Photo3DError.captureFailed(reason(error)) }

        let run = CaptureRun(onEvent: onEvent)
        let twice = options.height != nil
        try await run.process([.modelFile(url: draft, detail: options.detail.request), .poses] + (twice ? [.bounds] : []),
                              in: session, share: twice ? 0...0.7 : 0...1)
        if let height = options.height, let box = run.box {
            // Written again at its real size. Measured on the model: the box's
            // own units are not the file's, and it has a margin round it.
            let found = try ModelInspector.facts(of: draft).size[1]
            guard found > 0 else { throw Photo3DError.captureFailed("no object was found in the photos") }
            try? FileManager.default.removeItem(at: draft)
            let sized = PhotogrammetrySession.Request.Geometry(bounds: box, transform: Transform(scale: SIMD3(repeating: Float(height / found))))
            try await run.process([.modelFile(url: draft, detail: options.detail.request, geometry: sized)], in: session, share: 0.7...1)
        }
        guard FileManager.default.fileExists(atPath: draft.path) else { throw Photo3DError.captureFailed("no model came out") }
        do {
            _ = try FileManager.default.replaceItemAt(output, withItemAt: draft)
        } catch {
            throw Photo3DError.unwritable("\(output.path): \(error.localizedDescription)")
        }
        return CaptureReport(photos: photos.count, placed: run.placed, skipped: run.skipped)
    }

    static func reason(_ error: any Error) -> String {
        (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
    }
}

extension CaptureDetail {
    /// Object Capture's own name for this detail.
    var request: PhotogrammetrySession.Request.Detail {
        switch self {
        case .preview: .preview
        case .reduced: .reduced
        case .medium: .medium
        case .full: .full
        case .raw: .raw
        }
    }
}
