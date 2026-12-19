//
//  MeshMath.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

/// Small sums over a mesh's triangles.
enum MeshMath {

    static func cross(_ a: SIMD3<Float>, _ b: SIMD3<Float>) -> SIMD3<Float> {
        SIMD3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
    }

    /// Points out of a triangle, twice its area long.
    static func cross(_ mesh: TriangleMesh, triangle t: Int) -> SIMD3<Float> {
        let a = mesh.positions[Int(mesh.indices[t * 3])]
        return cross(mesh.positions[Int(mesh.indices[t * 3 + 1])] - a, mesh.positions[Int(mesh.indices[t * 3 + 2])] - a)
    }

    static func unit(_ v: SIMD3<Float>) -> SIMD3<Float> {
        let length = (v * v).sum().squareRoot()
        return length > 0 ? v / length : SIMD3(0, 1, 0)
    }

    /// Smooth normals: each corner's triangles, weighed by size.
    static func normals(_ mesh: TriangleMesh) -> [SIMD3<Float>] {
        var sums = [SIMD3<Float>](repeating: .zero, count: mesh.positions.count)
        for t in 0..<mesh.triangleCount {
            let out = cross(mesh, triangle: t)
            for k in 0..<3 { sums[Int(mesh.indices[t * 3 + k])] += out }
        }
        return sums.map(unit)
    }

    /// The mesh without the corners no triangle uses.
    static func compacted(_ mesh: TriangleMesh) -> TriangleMesh {
        var place = [Int32](repeating: -1, count: mesh.positions.count)
        var out = TriangleMesh()
        out.indices.reserveCapacity(mesh.indices.count)
        for index in mesh.indices {
            if place[Int(index)] < 0 {
                place[Int(index)] = Int32(out.positions.count)
                out.positions.append(mesh.positions[Int(index)])
            }
            out.indices.append(UInt32(place[Int(index)]))
        }
        return out
    }
}
