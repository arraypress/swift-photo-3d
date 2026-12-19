//
//  MeshSlice.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

/// Cuts a mesh along a plane.
enum MeshSlice {

    static func keep(_ mesh: TriangleMesh, below distance: Float, along way: SIMD3<Float>) -> TriangleMesh {
        let over = mesh.positions.map { ($0 * way).sum() - distance }
        guard over.contains(where: { $0 > 0 }) else { return mesh }
        var out = TriangleMesh(positions: mesh.positions), cuts: [UInt64: UInt32] = [:]
        out.indices.reserveCapacity(mesh.indices.count)
        // One new corner for each cut edge, shared by both its triangles.
        func cut(_ a: UInt32, _ b: UInt32) -> UInt32 {
            let key = UInt64(min(a, b)) << 32 | UInt64(max(a, b))
            if let found = cuts[key] { return found }
            let low = Int(min(a, b)), high = Int(max(a, b)), share = over[low] / (over[low] - over[high])
            out.positions.append(mesh.positions[low] + (mesh.positions[high] - mesh.positions[low]) * share)
            cuts[key] = UInt32(out.positions.count - 1)
            return cuts[key]!
        }
        for t in stride(from: 0, to: mesh.indices.count, by: 3) {
            let corners = Array(mesh.indices[t..<t + 3])
            var ring: [UInt32] = []
            for k in 0..<3 {
                let a = corners[k], b = corners[(k + 1) % 3]
                if over[Int(a)] <= 0 { ring.append(a) }
                if (over[Int(a)] <= 0) != (over[Int(b)] <= 0) { ring.append(cut(a, b)) }
            }
            for k in 1..<max(2, ring.count - 1) where ring.count > 2 { out.indices += [ring[0], ring[k], ring[k + 1]] }
        }
        return MeshMath.compacted(out)
    }
}
