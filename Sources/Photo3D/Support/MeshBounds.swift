//
//  MeshBounds.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

/// The box round a set of points.
enum MeshBounds {
    static func of(_ points: some Sequence<SIMD3<Float>>) -> (min: SIMD3<Float>, max: SIMD3<Float>) {
        var low = SIMD3<Float>(repeating: .infinity), high = SIMD3<Float>(repeating: -.infinity)
        for point in points {
            low = pointwiseMin(low, point)
            high = pointwiseMax(high, point)
        }
        return low.x > high.x ? (.zero, .zero) : (low, high)
    }
}
