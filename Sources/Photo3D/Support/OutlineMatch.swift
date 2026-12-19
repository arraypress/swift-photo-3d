//
//  OutlineMatch.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

import Foundation

/// How well a turned model covers the outline it came from.
enum OutlineMatch {

    /// The shared area of the photo's outline and the model's, over the area
    /// of both together.
    static func share(profile: [ProfilePoint], outline: Outline, axis: AxisFit.Line, _ camera: CameraView) -> Double {
        let count = outline.left.count, bins = min(count, 400)
        var model = [Double](repeating: 0, count: bins)
        for (a, b) in zip(profile, profile.dropFirst()) {
            for part in 0..<3 {
                let share = Double(part) / 3
                let ring = ProfilePoint(drop: a.drop + (b.drop - a.drop) * share, radius: a.radius + (b.radius - a.radius) * share)
                for step in 0...48 {
                    let spot = Projection.point(drop: ring.drop, radius: ring.radius, angle: Double(step) / 48 * .pi, camera)
                    let bin = Int(((spot.row - Double(outline.top)) / Double(count) * Double(bins)).rounded(.down))
                    if model.indices.contains(bin) { model[bin] = max(model[bin], spot.across) }
                }
            }
        }
        var both = 0.0, either = 0.0
        for bin in 0..<bins {
            let n = min(count - 1, Int((Double(bin) + 0.5) / Double(bins) * Double(count)))
            let middle = axis.column(at: Double(outline.top + n) + 0.5)
            for side in [middle - outline.left[n], outline.right[n] - middle] {
                both += min(max(0, side), model[bin])
                either += max(side, model[bin])
            }
        }
        return either > 0 ? both / either : 0
    }
}
