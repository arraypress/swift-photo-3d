//
//  TurnedHull.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

import Foundation

/// The round shape inside an outline: for every height, the widest ring
/// that still projects within the photo's edges.
///
/// A row's width is not the ring's radius at that height. Seen from above,
/// a flat base bulges below its own edge and a rim's far side shows above
/// it; taken row by row those bulges would turn into a rounded base and a
/// domed top.
enum TurnedHull {

    /// Angles that cover half a ring; the other half mirrors it.
    private static let angles = (0...36).map { Double($0) / 36 * .pi }

    /// The half width at a row, between the rows measured; 0 outside them.
    static func width(_ halfWidths: [Double], top: Int, at row: Double) -> Double {
        let place = row - Double(top) - 0.5
        guard place >= -0.5, place <= Double(halfWidths.count) - 0.5 else { return 0 }
        let low = min(halfWidths.count - 1, max(0, Int(place.rounded(.down)))), high = min(halfWidths.count - 1, low + 1)
        let share = min(1, max(0, place - Double(low)))
        return halfWidths[low] * (1 - share) + halfWidths[high] * share
    }

    /// The widest ring at `row` that stays inside the outline.
    static func radius(at row: Double, halfWidths: [Double], top: Int, _ camera: CameraView) -> Double {
        let (drop, unit) = Projection.ring(at: row, camera)
        // A tangent grazes a little in front of the axis, so a ring can be
        // slightly narrower than its row; it is never wider.
        var low = 0.0, high = min(0.9, width(halfWidths, top: top, at: row) * unit)
        func fits(_ radius: Double) -> Bool {
            angles.allSatisfy { angle in
                let spot = Projection.point(drop: drop, radius: radius, angle: angle, camera)
                return spot.across <= width(halfWidths, top: top, at: spot.row) + 0.35
            }
        }
        if fits(high) { return high }
        for _ in 0..<18 {
            let middle = (low + high) / 2
            if fits(middle) { low = middle } else { high = middle }
        }
        return low
    }

    /// The rows a ring covers.
    static func reach(drop: Double, radius: Double, _ camera: CameraView) -> ClosedRange<Double> {
        let near = Projection.point(drop: drop, radius: radius, angle: 0, camera).row
        let far = Projection.point(drop: drop, radius: radius, angle: .pi, camera).row
        return min(near, far)...max(near, far)
    }

    /// The object's profile, top ring first, cut flat at the top and base.
    static func profile(halfWidths: [Double], top: Int, _ camera: CameraView) -> [ProfilePoint] {
        let bottom = Double(top + halfWidths.count)
        let step = max(0.5, Double(halfWidths.count) / 900)
        var rings: [(ring: ProfilePoint, reach: ClosedRange<Double>)] = stride(from: Double(top) + 0.25, through: bottom - 0.25, by: step).map { row in
            let radius = radius(at: row, halfWidths: halfWidths, top: top, camera)
            let ring = ProfilePoint(drop: Projection.ring(at: row, camera).drop, radius: radius)
            return (ring, reach(drop: ring.drop, radius: radius, camera))
        }
        // Every ring touching the outline's lowest row explains it as well as
        // the next; the highest of them is the flat base's edge, and what is
        // below it would be a point hidden underneath. The same at the top.
        let slack = 1.0 + step
        if let base = rings.firstIndex(where: { $0.reach.upperBound >= bottom - slack }) { rings.removeSubrange((base + 1)...) }
        if let rim = rings.lastIndex(where: { $0.reach.lowerBound <= Double(top) + slack }) { rings.removeSubrange(..<rim) }
        return level(rings.map(\.ring))
    }

    /// Takes off the shallow cone a slightly wrong tilt leaves on a flat end:
    /// rings within about six degrees of level with a wider one.
    static func level(_ rings: [ProfilePoint]) -> [ProfilePoint] {
        func shallow(_ tip: ProfilePoint, _ ring: ProfilePoint) -> Bool {
            ring.radius > tip.radius && abs(ring.drop - tip.drop) < 0.105 * (ring.radius - tip.radius)
        }
        guard rings.count > 2 else { return rings }
        let start = rings.indices.last { shallow(rings[0], rings[$0]) && $0 < rings.count / 2 } ?? 0
        let end = rings.indices.first { shallow(rings[rings.count - 1], rings[$0]) && $0 > rings.count / 2 } ?? rings.count - 1
        return Array(rings[start...end])
    }
}
