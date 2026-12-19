//
//  LatheBuilder.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

import Foundation

/// Turns a profile into triangles.
enum LatheBuilder {

    /// Steps round the circle.
    static let segments = 144
    /// Corners sharper than this keep a hard edge.
    private static let crease = cos(35 * Double.pi / 180)

    /// A ring in metres: its radius, and its height above the base.
    struct Ring: Equatable, Sendable {
        var radius: Double
        var height: Double
    }

    /// The surface swept by `rings`, listed so that outwards is on the left
    /// hand going along them: downwards for an outside, upwards for an inside.
    static func sweep(_ rings: [Ring], name: String, material: Material) -> MeshPart {
        var part = MeshPart(name: name, material: material)
        guard rings.count > 1 else { return part }
        var along = [0.0]
        for n in 1..<rings.count { along.append(along[n - 1] + hypot(rings[n].radius - rings[n - 1].radius, rings[n].height - rings[n - 1].height)) }
        let total = max(1e-12, along[along.count - 1])
        // Outward normal of each band: (radius, height) parts.
        let bands = (0..<(rings.count - 1)).map { n -> SIMD2<Double> in
            let across = rings[n + 1].radius - rings[n].radius, up = rings[n + 1].height - rings[n].height
            let length = max(1e-12, hypot(across, up))
            return SIMD2(-up / length, across / length)
        }
        func ring(_ n: Int, _ normal: SIMD2<Double>) -> UInt32 {
            let first = UInt32(part.positions.count)
            for k in 0...segments {
                let angle = Double(k % segments) / Double(segments) * 2 * .pi
                part.positions.append(SIMD3(Float(rings[n].radius * sin(angle)), Float(rings[n].height), Float(rings[n].radius * cos(angle))))
                part.normals.append(SIMD3(Float(normal.x * sin(angle)), Float(normal.y), Float(normal.x * cos(angle))))
                part.uvs.append(SIMD2(Float(k) / Float(segments), Float(along[n] / total)))
            }
            return first
        }
        var upper = ring(0, bands[0])
        for n in bands.indices {
            let smooth = n + 1 < bands.count && (bands[n] * bands[n + 1]).sum() > crease
            let blended = smooth ? bands[n] + bands[n + 1] : bands[n]
            let lower = ring(n + 1, blended / max(1e-12, hypot(blended.x, blended.y)))
            for k in 0..<UInt32(segments) {
                if rings[n].radius > 1e-9 { part.indices += [upper + k, lower + k, upper + k + 1] }
                if rings[n + 1].radius > 1e-9 { part.indices += [upper + k + 1, lower + k, lower + k + 1] }
            }
            upper = smooth || n + 1 == bands.count ? lower : ring(n + 1, bands[n + 1])
        }
        return part
    }

    /// A flat disc facing up, its texture laid over it as seen from above.
    static func disc(radius: Double, height: Double, name: String, material: Material) -> MeshPart {
        var part = MeshPart(name: name, positions: [SIMD3(0, Float(height), 0)], normals: [SIMD3(0, 1, 0)], uvs: [SIMD2(0.5, 0.5)], material: material)
        for k in 0..<segments {
            let angle = Double(k) / Double(segments) * 2 * .pi
            part.positions.append(SIMD3(Float(radius * sin(angle)), Float(height), Float(radius * cos(angle))))
            part.normals.append(SIMD3(0, 1, 0))
            part.uvs.append(SIMD2(Float(0.5 + 0.5 * sin(angle)), Float(0.5 + 0.5 * cos(angle))))
            part.indices += [0, UInt32(k + 1), UInt32((k + 1) % segments + 1)]
        }
        return part
    }
}
