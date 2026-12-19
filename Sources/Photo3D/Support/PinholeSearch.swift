//
//  PinholeSearch.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

import Foundation

/// Finds the rings of corners round tiny tunnels.
struct PinholeSearch {

    /// A ring that can be shrunk to nothing has no more than this inside it.
    private static let patch = 600

    private let mesh: TriangleMesh
    private let width: Float
    /// The longest way round a hole that counts: no point on a ring is
    /// further than half of it from any other.
    private let longest: Float
    private let normals: [SIMD3<Float>]
    private let sides: [UInt64: Int32]
    private let starts: [Int32]
    private let beside: [UInt32]

    init(_ mesh: TriangleMesh, width: Float) {
        self.mesh = mesh
        self.width = width
        longest = width * .pi * 2.2
        normals = MeshMath.normals(mesh)
        var sides: [UInt64: Int32] = [:]
        sides.reserveCapacity(mesh.indices.count)
        for t in 0..<mesh.triangleCount { for k in 0..<3 { sides[Self.key(mesh.indices[t * 3 + k], mesh.indices[t * 3 + (k + 1) % 3])] = Int32(t) } }
        self.sides = sides
        var starts = [Int32](repeating: 0, count: mesh.positions.count + 1)
        for index in mesh.indices { starts[Int(index) + 1] += 1 }
        for n in 1..<starts.count { starts[n] += starts[n - 1] }
        self.starts = starts
        // Each corner's neighbours: the one that follows it in each triangle.
        var fill = starts, beside = [UInt32](repeating: 0, count: mesh.indices.count)
        for t in 0..<mesh.triangleCount {
            for k in 0..<3 {
                let a = Int(mesh.indices[t * 3 + k])
                beside[Int(fill[a])] = mesh.indices[t * 3 + (k + 1) % 3]
                fill[a] += 1
            }
        }
        self.beside = beside
    }

    private static func key(_ a: UInt32, _ b: UInt32) -> UInt64 { UInt64(a) << 32 | UInt64(b) }

    /// The shortest ring round each tunnel, none touching another.
    func rings() -> [[UInt32]] {
        var each = [(length: Float, ring: [UInt32])?](repeating: nil, count: mesh.positions.count)
        let chunk = 512
        each.withUnsafeMutableBufferPointer { buffer in
            nonisolated(unsafe) let buffer = buffer
            DispatchQueue.concurrentPerform(iterations: (buffer.count + chunk - 1) / chunk) { part in
                for corner in part * chunk..<min((part + 1) * chunk, buffer.count) { buffer[corner] = ring(through: UInt32(corner)) }
            }
        }
        let found = each.compactMap { $0 }.sorted { ($0.length, $0.ring[0]) < ($1.length, $1.ring[0]) }
        var used = Set<UInt32>(), rings: [[UInt32]] = []
        for (_, ring) in found where !ring.contains(where: used.contains) {
            rings.append(ring)
            used.formUnion(ring)
            for corner in ring { used.formUnion(neighbours(corner)) }
        }
        return rings
    }

    private func neighbours(_ corner: UInt32) -> ArraySlice<UInt32> { beside[Int(starts[Int(corner)])..<Int(starts[Int(corner) + 1])] }

    private func ring(through start: UInt32) -> (length: Float, ring: [UInt32])? {
        // A little walk outwards. Where two ways round meet, they make a ring.
        let home = mesh.positions[Int(start)], reach = longest / 2
        var parent: [UInt32: UInt32] = [start: start], branch: [UInt32: UInt32] = [:], queue = [start], n = 0
        while n < queue.count, queue.count < 500 {
            let at = queue[n]
            n += 1
            for next in neighbours(at) where parent[next] == nil {
                let step = mesh.positions[Int(next)] - home
                guard (step * step).sum() < reach * reach else { continue }
                parent[next] = at
                branch[next] = at == start ? next : branch[at]
                queue.append(next)
            }
        }
        func path(_ from: UInt32) -> [UInt32] {
            var path = [from]
            while path[path.count - 1] != start { path.append(parent[path[path.count - 1]]!) }
            return path
        }
        var best: (length: Float, ring: [UInt32])?
        for a in queue where a != start {
            for b in neighbours(a) where b != start && parent[b] != nil && parent[a] != b && parent[b] != a && branch[a] != branch[b] {
                // Down one way, back up the other.
                let ring = Array(path(a).reversed()) + path(b).dropLast()
                var length: Float = 0
                for k in ring.indices {
                    let step = mesh.positions[Int(ring[(k + 1) % ring.count])] - mesh.positions[Int(ring[k])]
                    length += (step * step).sum().squareRoot()
                }
                if length > longest || length >= best?.length ?? .infinity { continue }
                if length > width * .pi * 1.2, !isNarrow(ring) { continue }
                if isHollow(ring), goesThrough(ring) { best = (length, ring) }
            }
        }
        return best
    }

    /// Whether the ring is round a hole and not round a strand: the surface
    /// faces the ring's middle, or, in a wall too thin for that, spreads away
    /// from it and not along it.
    private func isHollow(_ ring: [UInt32]) -> Bool {
        let count = Float(ring.count), middle = ring.reduce(SIMD3<Float>.zero) { $0 + mesh.positions[Int($1)] } / count
        let mean = ring.reduce(SIMD3<Float>.zero) { $0 + normals[Int($1)] } / count
        // All facing one way: a ring drawn on an unbroken surface.
        if (mean * mean).sum() > 0.8 { return false }
        let facing = ring.reduce(Float(0)) { $0 + (normals[Int($1)] * MeshMath.unit(middle - mesh.positions[Int($1)])).sum() } / count
        if facing > 0.4 { return true }
        guard facing > -0.1 else { return false }
        var axis = SIMD3<Float>.zero
        for k in ring.indices { axis += MeshMath.cross(mesh.positions[Int(ring[k])] - middle, mesh.positions[Int(ring[(k + 1) % ring.count])] - middle) }
        axis = MeshMath.unit(axis)
        func parts(_ corner: UInt32) -> (out: Float, along: Float) {
            let step = mesh.positions[Int(corner)] - middle, along = (step * axis).sum(), out = step - axis * along
            return ((out * out).sum().squareRoot(), abs(along))
        }
        let radius = ring.reduce(Float(0)) { $0 + parts($1).out } / count
        var out: Float = 0, along: Float = 0
        for corner in ring {
            for next in neighbours(corner) where !ring.contains(next) {
                let part = parts(next)
                out += part.out - radius
                along += part.along
            }
        }
        return out > along * 1.5
    }

    /// Whether a long ring is a slit: no wider than a pinhole, whatever its length.
    private func isNarrow(_ ring: [UInt32]) -> Bool {
        let middle = ring.reduce(SIMD3<Float>.zero) { $0 + mesh.positions[Int($1)] } / Float(ring.count)
        let steps = ring.map { mesh.positions[Int($0)] - middle }
        var axis = SIMD3<Float>.zero
        for k in steps.indices { axis += MeshMath.cross(steps[k], steps[(k + 1) % steps.count]) }
        axis = MeshMath.unit(axis)
        let u = MeshMath.unit(MeshMath.cross(abs(axis.x) < 0.9 ? SIMD3(1, 0, 0) : SIMD3(0, 1, 0), axis)), v = MeshMath.cross(axis, u)
        return (0..<12).contains { n in
            let turn = Float(n) * .pi / 12, way = u * cos(turn) + v * sin(turn), reach = steps.map { ($0 * way).sum() }
            return reach.max()! - reach.min()! <= width
        }
    }

    /// Whether the ring cuts off no small patch on either side: one that does
    /// is only drawn on the surface.
    private func goesThrough(_ ring: [UInt32]) -> Bool {
        var wall = Set<UInt64>()
        for k in ring.indices {
            wall.insert(Self.key(ring[k], ring[(k + 1) % ring.count]))
            wall.insert(Self.key(ring[(k + 1) % ring.count], ring[k]))
        }
        var seen: [Set<Int32>] = [[], []], queues: [[Int32]] = [[], []], at = [0, 0]
        for k in ring.indices {
            let a = ring[k], b = ring[(k + 1) % ring.count]
            for (side, key) in [Self.key(a, b), Self.key(b, a)].enumerated() {
                if let t = sides[key], seen[side].insert(t).inserted { queues[side].append(t) }
            }
        }
        // Both sides at once, so a small one is found at once.
        while queues[0].count <= Self.patch || queues[1].count <= Self.patch {
            for side in 0...1 {
                guard at[side] < queues[side].count else { return false }
                let t = Int(queues[side][at[side]])
                at[side] += 1
                for k in 0..<3 {
                    let a = mesh.indices[t * 3 + k], b = mesh.indices[t * 3 + (k + 1) % 3]
                    if wall.contains(Self.key(a, b)) { continue }
                    if let next = sides[Self.key(b, a)], seen[side].insert(next).inserted { queues[side].append(next) }
                }
            }
        }
        return true
    }
}
