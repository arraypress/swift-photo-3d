//
//  PitchFit.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

import Foundation

/// Works out how far down a camera was tilted from how far a flat base, and
/// a level rim, bulge.
enum PitchFit {

    /// The steepest view of the base considered: about 65 degrees.
    private static let steepest = 1.15
    /// A worse miss than this is not a flat end: a ball, a round-bottomed
    /// bowl, a domed lid, or a foot that is out of sight.
    static let believable = 0.02
    /// The tilt taken then: a photo of something on a table, from a chair.
    static let usual = 10 * Double.pi / 180

    /// One end of the object.
    enum End { case base, top }

    /// The tilt whose view of the object's flat ends best follows the
    /// photo's bottom and top edges.
    ///
    /// The base alone is not enough: a foot with a rounded edge bulges more
    /// than a sharp one, and reads as a steeper view. A level rim at the top
    /// settles it; a domed top, which no tilt explains, is left out.
    ///
    /// - Returns: The tilt in radians, the base's mean miss as a share of
    ///   its radius, and whether the two ends make it ``believable``.
    static func fit(outline: Outline, halfWidths: [Double], axis: AxisFit.Line, focal: Double, centreRow: Double) -> (pitch: Double, error: Double, isBelievable: Bool) {
        func errors(_ pitch: Double) -> (base: Double, top: Double) {
            let camera = CameraView(focal: focal, centreRow: centreRow, pitch: pitch)
            return (miss(.base, outline: outline, halfWidths: halfWidths, axis: axis, camera),
                    miss(.top, outline: outline, halfWidths: halfWidths, axis: axis, camera))
        }
        func best(_ tilts: [Double]) -> (pitch: Double, error: Double, isBelievable: Bool) {
            let all = tilts.map { ($0, errors($0)) }
            let flatTop = all.contains { $0.1.top <= believable / 2 }
            let cost = { (found: (Double, (base: Double, top: Double))) in found.1.base + (flatTop ? min(found.1.top, 0.1) : 0) }
            let winner = all.min { cost($0) < cost($1) }!
            // Seen steeply, a tapered pot's sides hide part of its base's edge;
            // a rim that fits to the hair vouches for the tilt instead.
            let (base, top) = winner.1
            return (winner.0, base, base <= believable || (base <= believable * 2 && top <= believable / 4))
        }
        let coarse = best(stride(from: -30.0, through: 75, by: 1).map { $0 * .pi / 180 })
        return best(stride(from: -1.0, through: 1, by: 0.05).map { coarse.pitch + $0 * .pi / 180 })
    }

    /// How far, on average, a level ring at one end misses the photo's edge
    /// there, as a share of its radius; infinite when none could be it.
    static func miss(_ end: End, outline: Outline, halfWidths: [Double], axis: AxisFit.Line, _ camera: CameraView) -> Double {
        let count = Double(halfWidths.count), top = Double(outline.top), bottom = top + count
        let edge = end == .base ? bottom : top
        let angle = camera.pitch + atan((edge - camera.centreRow) / camera.focal)
        // The base is level with the camera or below it, and not so far below
        // that the photo is of the object's top.
        if end == .base, angle < 0 || angle > steepest { return .infinity }
        if abs(angle) > 1.4 { return .infinity }
        // How wide the object is just inside its edge. A ring much narrower
        // than this follows only the middle of that edge, which any level
        // view of a tiny ring does perfectly.
        let inside = TurnedHull.width(halfWidths, top: outline.top, at: end == .base ? bottom - count * 0.05 : top + count * 0.05)
        // The side of the ring that makes the edge: the near one below, and
        // above the far one from above or the near one from below.
        let facing = end == .base || angle < 0 ? 0.0 : Double.pi

        // The ring that just reaches the edge.
        var low = top, high = bottom, radius = 0.0
        for _ in 0..<20 {
            let row = (low + high) / 2
            let (drop, unit) = Projection.ring(at: row, camera)
            radius = min(0.9, TurnedHull.width(halfWidths, top: outline.top, at: row) * unit)
            let reached = Projection.point(drop: drop, radius: radius, angle: facing, camera).row
            if reached > edge { high = row } else { low = row }
        }
        let (drop, unit) = Projection.ring(at: (low + high) / 2, camera)
        guard radius > 0, radius / unit >= inside * 0.8 else { return .infinity }

        let columns = end == .base ? outline.underside : outline.crown
        var total = 0.0, found = 0.0
        for step in 0...24 {
            let spot = Projection.point(drop: drop, radius: radius, angle: facing + Double(step) / 24 * 1.2 * (facing > 0 ? -1 : 1), camera)
            let middle = axis.column(at: spot.row)
            // The better side: a handle or a spout spoils only one.
            let misses = [middle - spot.across, middle + spot.across].compactMap { column -> Double? in
                let x = Int(column)
                return columns.indices.contains(x) && columns[x] >= 0 ? abs(columns[x] - spot.row) : nil
            }
            guard let nearest = misses.min() else { continue }
            total += nearest
            found += 1
        }
        return found > 12 ? total / found * unit / radius : .infinity
    }
}
