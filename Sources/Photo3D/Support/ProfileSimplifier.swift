//
//  ProfileSimplifier.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

/// Drops the rings a straight line between their neighbours already gives.
enum ProfileSimplifier {

    /// Douglas–Peucker: every dropped ring lies within `tolerance` of the result.
    static func simplify(_ points: [ProfilePoint], tolerance: Double) -> [ProfilePoint] {
        guard points.count > 2 else { return points }
        var keep = [Bool](repeating: false, count: points.count)
        keep[0] = true
        keep[points.count - 1] = true
        var spans = [(0, points.count - 1)]
        while let (first, last) = spans.popLast() {
            guard last - first > 1 else { continue }
            let a = points[first], b = points[last]
            let across = b.radius - a.radius, down = b.drop - a.drop
            let length = max(1e-12, (across * across + down * down).squareRoot())
            var worst = (index: first, distance: 0.0)
            for n in (first + 1)..<last {
                let distance = abs((points[n].radius - a.radius) * down - (points[n].drop - a.drop) * across) / length
                if distance > worst.distance { worst = (n, distance) }
            }
            guard worst.distance > tolerance else { continue }
            keep[worst.index] = true
            spans += [(first, worst.index), (worst.index, last)]
        }
        return points.indices.filter { keep[$0] }.map { points[$0] }
    }

    /// A running mean along the profile that does not round its corners off:
    /// a ring is averaged only with neighbours of nearly its own radius.
    static func smooth(_ points: [ProfilePoint], reach: Int, corner: Double) -> [ProfilePoint] {
        points.indices.map { n in
            var total = 0.0, weight = 0.0
            for m in max(0, n - reach)...min(points.count - 1, n + reach) where abs(points[m].radius - points[n].radius) < corner {
                // Both sides or neither, or the ends would be pulled inwards.
                let mirror = 2 * n - m
                guard points.indices.contains(mirror), abs(points[mirror].radius - points[n].radius) < corner else { continue }
                let share = Double(reach + 1 - abs(m - n))
                total += points[m].radius * share
                weight += share
            }
            return ProfilePoint(drop: points[n].drop, radius: weight > 0 ? total / weight : points[n].radius)
        }
    }
}
