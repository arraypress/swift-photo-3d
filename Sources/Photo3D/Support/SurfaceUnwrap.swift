//
//  SurfaceUnwrap.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

import Foundation

/// Peels the photographed side off an object and wraps it all the way round.
enum SurfaceUnwrap {

    /// How many times the front of the photo goes round.
    private static let repeats = 3
    /// Degrees either side of a join over which one copy fades into the next.
    private static let fade = 14.0

    /// The texture for a profile: angle 0 at the left edge, the profile's
    /// first ring at the top, rows spaced by distance along it.
    static func texture(of image: PixelImage, axis: Double, camera: CameraView, profile: [ProfilePoint], width: Int, height: Int) -> PixelImage {
        let along = lengths(profile)
        let window = 360 / Double(repeats)
        var rows = [[SIMD3<Double>]?](repeating: nil, count: height)
        for j in 0..<height {
            let spot = place(profile, along, at: (Double(j) + 0.5) / Double(height) * along[along.count - 1])
            guard isSeen(spot.point, segment: spot.segment, profile),
                  sample(image, axis, camera, spot.point, degrees: 0) != nil else { continue }
            var row = [SIMD3<Double>](repeating: .zero, count: width), complete = true
            for i in 0..<width {
                let degrees = (Double(i) + 0.5) * 360 / Double(width)
                let off = (degrees + window / 2).truncatingRemainder(dividingBy: window) - window / 2
                guard let near = sample(image, axis, camera, spot.point, degrees: off) else { complete = false; break }
                let share = min(0.5, max(0, (abs(off) - (window / 2 - fade)) / (2 * fade)))
                if share > 0, let next = sample(image, axis, camera, spot.point, degrees: off - (off < 0 ? -window : window)) {
                    row[i] = near * (1 - share) + next * share
                } else {
                    row[i] = near
                }
            }
            if complete { rows[j] = evened(row, spread: Double(width) * 10 / 360) }
        }
        return filled(rows, width: width)
    }

    /// The flat top, as the photo shows it from above: a square holding the disc.
    static func top(of image: PixelImage, axis: Double, camera: CameraView, ring: ProfilePoint, size: Int) -> PixelImage {
        var out = [UInt8](repeating: 255, count: size * size * 4)
        for j in 0..<size {
            for i in 0..<size {
                let x = (Double(i) + 0.5) / Double(size) * 2 - 1, z = (Double(j) + 0.5) / Double(size) * 2 - 1
                // Just inside the rim, so the edge never picks up what is behind it.
                let reach = min(0.97, (x * x + z * z).squareRoot())
                let spot = Projection.point(drop: ring.drop, radius: ring.radius * reach, angle: atan2(x, z), camera)
                let (color, alpha) = PixelSampling.color(image, x: axis + spot.across, y: spot.row)
                guard alpha > 0 else { continue }
                for k in 0..<3 { out[(j * size + i) * 4 + k] = UInt8((color[k] * 255).rounded()) }
            }
        }
        return PixelImage(width: size, height: size, rgba: out)
    }

    /// A picture's mean colour over some of its rows.
    static func mean(_ image: PixelImage, rows: Range<Int>) -> SIMD3<Double> {
        var total = SIMD3<Double>.zero
        for n in stride(from: rows.lowerBound * image.width * 4, to: rows.upperBound * image.width * 4, by: 4) {
            total += SIMD3(Double(image.rgba[n]), Double(image.rgba[n + 1]), Double(image.rgba[n + 2]))
        }
        return total / (255 * Double(max(1, rows.count * image.width)))
    }

    /// Distance along a profile to each of its rings.
    static func lengths(_ profile: [ProfilePoint]) -> [Double] {
        var total = 0.0
        return profile.indices.map { n in
            if n > 0 { total += hypot(profile[n].radius - profile[n - 1].radius, profile[n].drop - profile[n - 1].drop) }
            return total
        }
    }

    private static func place(_ profile: [ProfilePoint], _ along: [Double], at distance: Double) -> (point: ProfilePoint, segment: Int) {
        let n = min(profile.count - 2, max(0, (along.firstIndex { $0 > distance } ?? profile.count - 1) - 1))
        let share = (distance - along[n]) / max(1e-12, along[n + 1] - along[n])
        return (ProfilePoint(drop: profile[n].drop + (profile[n + 1].drop - profile[n].drop) * share,
                             radius: profile[n].radius + (profile[n + 1].radius - profile[n].radius) * share), n)
    }

    /// Whether the front of a ring faces the camera with nothing in the way.
    static func isSeen(_ point: ProfilePoint, segment: Int, _ profile: [ProfilePoint]) -> Bool {
        let a = profile[segment], b = profile[segment + 1]
        // The camera is at distance 1, drop 0. Outwards is (down, -across).
        let outward = (b.drop - a.drop, a.radius - b.radius)
        let facing = outward.0 * (1 - point.radius) + outward.1 * -point.drop
        let grazing = hypot(outward.0, outward.1) * hypot(1 - point.radius, point.drop) * 0.12
        guard facing > grazing else { return false }
        for n in 0..<(profile.count - 1) where abs(n - segment) > 1 {
            if crosses(from: (point.radius, point.drop), to: (1, 0), (profile[n].radius, profile[n].drop), (profile[n + 1].radius, profile[n + 1].drop)) { return false }
        }
        return true
    }

    private static func crosses(from p: (Double, Double), to q: (Double, Double), _ a: (Double, Double), _ b: (Double, Double)) -> Bool {
        func side(_ u: (Double, Double), _ v: (Double, Double), _ w: (Double, Double)) -> Double {
            (v.0 - u.0) * (w.1 - u.1) - (v.1 - u.1) * (w.0 - u.0)
        }
        return side(p, q, a) * side(p, q, b) < 0 && side(a, b, p) * side(a, b, q) < 0
    }

    /// The photo's colour on a ring; a place just off the object's edge is
    /// taken from a little further in.
    private static func sample(_ image: PixelImage, _ axis: Double, _ camera: CameraView, _ point: ProfilePoint, degrees: Double) -> SIMD3<Double>? {
        for pull in 0..<12 {
            let angle = degrees * (1 - Double(pull) * 0.03) * .pi / 180
            let spot = Projection.point(drop: point.drop, radius: point.radius, angle: angle, camera)
            let (color, alpha) = PixelSampling.color(image, x: axis + spot.across, y: spot.row)
            if alpha > 0.9 { return color }
        }
        return nil
    }

    /// A row with the slow light-to-dark change across the photo taken out,
    /// so the repeats do not show as bands. Fine texture stays.
    private static func evened(_ row: [SIMD3<Double>], spread: Double) -> [SIMD3<Double>] {
        let count = row.count, reach = max(1, Int(spread))
        var slow = row
        // Three box averages round the circle are as good as a bell curve.
        for _ in 0..<3 {
            var next = slow, total = SIMD3<Double>.zero
            for n in -reach...reach { total += slow[(n + count) % count] }
            for n in 0..<count {
                next[n] = total / Double(2 * reach + 1)
                total += slow[(n + reach + 1) % count] - slow[(n - reach + count) % count]
            }
            slow = next
        }
        let middle = count / 12
        let level = (-middle...middle).reduce(SIMD3<Double>.zero) { $0 + slow[($1 + count) % count] } / Double(2 * middle + 1)
        return zip(row, slow).map { ($0 - $1 + level).clamped(lowerBound: .zero, upperBound: .one) }
    }

    /// Rows as pixels, each hidden one given its nearest seen row's colour.
    private static func filled(_ rows: [[SIMD3<Double>]?], width: Int) -> PixelImage {
        let means = rows.map { row in row.map { $0.reduce(.zero, +) / Double(width) } }
        let seen = rows.indices.filter { rows[$0] != nil }
        var out = [UInt8](repeating: 255, count: width * rows.count * 4)
        for j in rows.indices {
            let flat = seen.min { abs($0 - j) < abs($1 - j) }.flatMap { means[$0] } ?? SIMD3(repeating: 0.5)
            for i in 0..<width {
                let color = rows[j]?[i] ?? flat
                for k in 0..<3 { out[(j * width + i) * 4 + k] = UInt8((color[k] * 255).rounded()) }
            }
        }
        return PixelImage(width: width, height: rows.count, rgba: out)
    }
}
