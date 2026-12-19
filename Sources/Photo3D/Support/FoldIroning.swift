//
//  FoldIroning.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

/// Flattens folded-over triangles.
enum FoldIroning {

    private static let passes = 30

    static func ironed(_ mesh: TriangleMesh) -> TriangleMesh {
        var mesh = mesh
        var starts = [Int32](repeating: 0, count: mesh.positions.count + 1)
        for index in mesh.indices { starts[Int(index) + 1] += 1 }
        for n in 1..<starts.count { starts[n] += starts[n - 1] }
        var fill = starts, around = [Int32](repeating: 0, count: mesh.indices.count)
        for (n, index) in mesh.indices.enumerated() {
            around[Int(fill[Int(index)])] = Int32(n / 3)
            fill[Int(index)] += 1
        }
        func ring(_ corner: Int) -> ArraySlice<Int32> { around[Int(starts[corner])..<Int(starts[corner + 1])] }
        /// The triangle's own way, against that of the surface round it.
        func isFolded(_ t: Int) -> Bool {
            let own = MeshMath.cross(mesh, triangle: t)
            return (0..<3).contains { k in
                let way = ring(Int(mesh.indices[t * 3 + k])).reduce(SIMD3<Float>.zero) { $0 + MeshMath.cross(mesh, triangle: Int($1)) }
                return (way * own).sum() < 0
            }
        }
        var suspects = Array(0..<mesh.triangleCount)
        for _ in 0..<passes {
            let folded = suspects.filter(isFolded)
            if folded.isEmpty { break }
            let corners = Set(folded.flatMap { t in (0..<3).map { Int(mesh.indices[t * 3 + $0]) } })
            let moved = corners.map { corner in
                var sum = SIMD3<Float>.zero, count: Float = 0
                for t in ring(corner) {
                    for k in 0..<3 where Int(mesh.indices[Int(t) * 3 + k]) != corner {
                        sum += mesh.positions[Int(mesh.indices[Int(t) * 3 + k])]
                        count += 1
                    }
                }
                return (corner, sum / count)
            }
            for (corner, place) in moved { mesh.positions[corner] = place }
            // Only what has moved, and what touches it, can have changed.
            suspects = Array(Set(corners.flatMap { ring($0) }.flatMap { t in (0..<3).flatMap { ring(Int(mesh.indices[Int(t) * 3 + $0])) } }.map(Int.init)))
        }
        return mesh
    }
}
