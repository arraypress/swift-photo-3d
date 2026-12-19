//
//  Sharpness.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

import CoreVideo

/// Measures how much fine detail a frame holds.
enum Sharpness {

    /// The mean squared difference between a pixel and its neighbours, over
    /// the middle of the frame's brightness.
    static func of(_ frame: CVPixelBuffer) -> Double {
        CVPixelBufferLockBaseAddress(frame, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(frame, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddressOfPlane(frame, 0) else { return 0 }
        return of(base.assumingMemoryBound(to: UInt8.self), width: CVPixelBufferGetWidthOfPlane(frame, 0),
                  height: CVPixelBufferGetHeightOfPlane(frame, 0), stride: CVPixelBufferGetBytesPerRowOfPlane(frame, 0))
    }

    static func of(_ luma: UnsafePointer<UInt8>, width: Int, height: Int, stride rowBytes: Int) -> Double {
        // The object is in the middle; every third pixel is plenty.
        let columns = max(2, width / 6)..<min(width - 2, width * 5 / 6), rows = max(2, height / 6)..<min(height - 2, height * 5 / 6)
        guard !columns.isEmpty, !rows.isEmpty else { return 0 }
        var total = 0, count = 0
        for y in stride(from: rows.lowerBound, to: rows.upperBound, by: 3) {
            let row = luma + y * rowBytes
            for x in stride(from: columns.lowerBound, to: columns.upperBound, by: 3) {
                let around = Int(row[x - 2]) + Int(row[x + 2]) + Int(row[x - 2 * rowBytes]) + Int(row[x + 2 * rowBytes])
                let edge = 4 * Int(row[x]) - around
                total += edge * edge
                count += 1
            }
        }
        return Double(total) / Double(count)
    }
}
