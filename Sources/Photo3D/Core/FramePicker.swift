//
//  FramePicker.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

import AVFoundation
import CoreGraphics
import Foundation
import ImageIO

/// Takes the sharpest stills out of a video filmed round an object.
public enum FramePicker {

    /// Writes up to `count` evenly spread stills into a folder, each the
    /// sharpest frame of its stretch of the video.
    ///
    /// - Returns: How many were written.
    /// - Throws: ``Photo3DError/unreadable(_:)``, ``Photo3DError/unwritable(_:)``.
    public static func stills(from video: URL, count: Int, into folder: URL,
                              onProgress: @escaping @Sendable (Double) -> Void = { _ in }) async throws -> Int {
        let asset = AVURLAsset(url: video)
        guard let track = try? await asset.loadTracks(withMediaType: .video).first,
              let duration = try? await asset.load(.duration).seconds, duration > 0 else { throw Photo3DError.unreadable(video.lastPathComponent) }
        let times = try sharpest(asset, track, duration: duration, count: count) { onProgress($0 * 0.7) }

        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        generator.dynamicRangePolicy = .forceSDR
        var written = 0
        for await result in generator.images(for: times) {
            try Task.checkCancellation()
            guard let image = try? result.image else { continue }
            let file = folder.appendingPathComponent(String(format: "frame-%04d.jpg", written))
            guard let destination = CGImageDestinationCreateWithURL(file as CFURL, "public.jpeg" as CFString, 1, nil) else { throw Photo3DError.unwritable(file.path) }
            CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.95] as CFDictionary)
            guard CGImageDestinationFinalize(destination) else { throw Photo3DError.unwritable(file.path) }
            written += 1
            onProgress(0.7 + 0.3 * Double(written) / Double(max(1, times.count)))
        }
        guard written > 0 else { throw Photo3DError.unreadable(video.lastPathComponent) }
        return written
    }

    /// The time of the sharpest frame in each of `count` equal stretches.
    private static func sharpest(_ asset: AVAsset, _ track: AVAssetTrack, duration: Double, count: Int, onProgress: (Double) -> Void) throws -> [CMTime] {
        guard let reader = try? AVAssetReader(asset: asset) else { throw Photo3DError.unreadable("the video") }
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarFullRange,
        ])
        output.alwaysCopiesSampleData = false
        reader.add(output)
        guard reader.startReading() else { throw Photo3DError.unreadable("the video") }
        var best = [(sharpness: Double, time: CMTime)?](repeating: nil, count: max(1, count))
        while let sample = output.copyNextSampleBuffer() {
            try Task.checkCancellation()
            guard let frame = CMSampleBufferGetImageBuffer(sample) else { continue }
            let time = CMSampleBufferGetPresentationTimeStamp(sample)
            let slot = min(best.count - 1, max(0, Int(time.seconds / duration * Double(best.count))))
            let sharpness = Sharpness.of(frame)
            if sharpness > best[slot]?.sharpness ?? -1 { best[slot] = (sharpness, time) }
            onProgress(min(1, time.seconds / duration))
        }
        guard reader.status == .completed else { throw Photo3DError.unreadable("the video") }
        return best.compactMap { $0?.time }
    }
}
