//
//  ChartSheet.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

import Foundation

/// A surface cut into nearly flat pieces and laid out on one square.
struct ChartSheet {

    private static let padding = 4

    let size: Int
    /// For each new corner, the one it came from: corners on a cut are doubled.
    private(set) var corners: [UInt32] = []
    private(set) var uvs: [SIMD2<Float>] = []
    private(set) var indices: [UInt32] = []

    init(_ mesh: TriangleMesh, normals: [SIMD3<Float>], size: Int) {
        self.size = size
        let charts = Self.charts(mesh)
        // Each piece flattened along the way it faces, turned to its smallest box.
        var pieces: [(triangles: [Int32], corners: [UInt32], flat: [SIMD2<Float>], box: SIMD2<Float>)] = charts.map { triangles in
            var sum = SIMD3<Float>.zero, places: [UInt32: Int] = [:], corners: [UInt32] = []
            for t in triangles {
                sum += MeshMath.cross(mesh, triangle: Int(t))
                for k in 0..<3 {
                    let index = mesh.indices[Int(t) * 3 + k]
                    if places[index] == nil {
                        places[index] = corners.count
                        corners.append(index)
                    }
                }
            }
            let out = MeshMath.unit(sum)
            let u = MeshMath.unit(MeshMath.cross(abs(out.y) < 0.9 ? SIMD3(0, 1, 0) : SIMD3(1, 0, 0), out)), v = MeshMath.cross(out, u)
            let flat = corners.map { index in
                let p = mesh.positions[Int(index)]
                return SIMD2((p * u).sum(), -(p * v).sum())
            }
            var best: (flat: [SIMD2<Float>], box: SIMD2<Float>)?
            for step in 0..<6 {
                let angle = Float(step) * .pi / 12, c = cos(angle), s = sin(angle)
                var turned = flat.map { SIMD2($0.x * c - $0.y * s, $0.x * s + $0.y * c) }
                var low = turned[0], high = turned[0]
                for p in turned { low = pointwiseMin(low, p); high = pointwiseMax(high, p) }
                let box = high - low
                if let best, box.x * box.y >= best.box.x * best.box.y { continue }
                turned = turned.map { $0 - low }
                best = box.y <= box.x ? (turned, box) : (turned.map { SIMD2($0.y, box.x - $0.x) }, SIMD2(box.y, box.x))
            }
            return (triangles, corners, best!.flat, best!.box)
        }
        pieces.sort { $0.box.y > $1.box.y }

        // The largest scale at which rows of pieces fit.
        func layout(_ scale: Float) -> [SIMD2<Float>]? {
            let gap = Float(Self.padding), limit = Float(size) - gap
            var at = SIMD2(gap, gap), row: Float = 0, places: [SIMD2<Float>] = []
            places.reserveCapacity(pieces.count)
            for piece in pieces {
                let box = piece.box * scale
                if at.x + box.x > limit {
                    at = SIMD2(gap, at.y + row + gap)
                    row = 0
                }
                guard at.x + box.x <= limit, at.y + box.y <= limit else { return nil }
                places.append(at)
                at.x += box.x + gap
                row = max(row, box.y)
            }
            return places
        }
        let area = pieces.reduce(Float(0)) { $0 + $1.box.x * $1.box.y }
        var low: Float = 0, high = Float(size) / max(area, 1e-20).squareRoot()
        for _ in 0..<24 {
            let middle = (low + high) / 2
            if layout(middle) == nil { high = middle } else { low = middle }
        }
        let places = layout(low) ?? pieces.map { _ in .zero }
        for (piece, place) in zip(pieces, places) {
            let base = UInt32(corners.count)
            var local: [UInt32: UInt32] = [:]
            for (n, index) in piece.corners.enumerated() {
                local[index] = base + UInt32(n)
                corners.append(index)
                uvs.append((piece.flat[n] * low + place) / Float(size))
            }
            for t in piece.triangles { for k in 0..<3 { indices.append(local[mesh.indices[Int(t) * 3 + k]]!) } }
        }
    }

    /// Triangles grouped so that each group faces much the same way.
    private static func charts(_ mesh: TriangleMesh) -> [[Int32]] {
        let count = mesh.triangleCount, normals = (0..<count).map { MeshMath.unit(MeshMath.cross(mesh, triangle: $0)) }
        var sides: [UInt64: Int32] = [:]
        sides.reserveCapacity(count * 3)
        for t in 0..<count { for k in 0..<3 { sides[key(mesh, t, k)] = Int32(t) } }
        var beside = [SIMD3<Int32>](repeating: SIMD3(repeating: -1), count: count)
        for t in 0..<count {
            for k in 0..<3 {
                let back = UInt64(mesh.indices[t * 3 + (k + 1) % 3]) << 32 | UInt64(mesh.indices[t * 3 + k])
                beside[t][k] = sides[back] ?? -1
            }
        }
        // Grown from a seed while the surface stays within `bend` of the way the seed's patch faces.
        func grown(_ allowed: (Int) -> Bool, from seed: Int, facing: SIMD3<Float>, bend: Float, mark: (Int) -> Void) -> [Int32] {
            var group = [Int32(seed)], n = 0
            mark(seed)
            while n < group.count {
                for k in 0..<3 {
                    let next = Int(beside[Int(group[n])][k])
                    if next >= 0, allowed(next), (normals[next] * facing).sum() > bend {
                        mark(next)
                        group.append(Int32(next))
                    }
                }
                n += 1
            }
            return group
        }
        var chart = [Int32](repeating: -1, count: count), groups: [[Int32]] = []
        for seed in 0..<count where chart[seed] < 0 {
            // The seed's own way can be a wrinkle's, so its surroundings decide.
            var near: Set<Int> = [seed], ring = [seed], sum = normals[seed]
            for _ in 0..<4 {
                ring = ring.flatMap { t in (0..<3).map { Int(beside[t][$0]) } }.filter { $0 >= 0 && chart[$0] < 0 && near.insert($0).inserted }
                for t in ring { sum += normals[t] }
            }
            let facing = MeshMath.unit(sum), id = Int32(groups.count)
            groups.append(grown({ chart[$0] < 0 }, from: seed, facing: facing, bend: 0.55) { chart[$0] = id })
        }
        // Scraps join the neighbour they share most edges with, if it faces roughly their way.
        for id in groups.indices where groups[id].count < 24 {
            var shared: [Int32: Int] = [:], sum = SIMD3<Float>.zero
            for t in groups[id] {
                sum += normals[Int(t)]
                for k in 0..<3 where beside[Int(t)][k] >= 0 && chart[Int(beside[Int(t)][k])] != Int32(id) { shared[chart[Int(beside[Int(t)][k])], default: 0] += 1 }
            }
            let facing = MeshMath.unit(sum)
            for (other, _) in shared.sorted(by: { ($0.value, $1.key) > ($1.value, $0.key) }) {
                let host = groups[Int(other)]
                let way = MeshMath.unit(host.prefix(2000).reduce(SIMD3<Float>.zero) { $0 + normals[Int($1)] })
                guard (way * facing).sum() > 0.5, groups[id].allSatisfy({ (normals[Int($0)] * way).sum() > 0.15 }) else { continue }
                for t in groups[id] { chart[Int(t)] = other }
                groups[Int(other)] += groups[id]
                groups[id] = []
                break
            }
        }
        return groups.filter { !$0.isEmpty }
    }

    private static func key(_ mesh: TriangleMesh, _ t: Int, _ k: Int) -> UInt64 {
        UInt64(mesh.indices[t * 3 + k]) << 32 | UInt64(mesh.indices[t * 3 + (k + 1) % 3])
    }

    /// The painted square. Gaps take the nearest paint, so no seam shows a
    /// line when the texture is blurred with distance.
    func picture(_ mesh: TriangleMesh, normals: [SIMD3<Float>], colors: ([SIMD3<Float>], [SIMD3<Float>]) throws -> [SIMD3<Float>]) rethrows -> PixelImage {
        // Which triangle each pixel belongs to: the one it is deepest inside.
        var owner = [Int32](repeating: -1, count: size * size), depth = [Float](repeating: -.infinity, count: size * size)
        var shares = [SIMD3<Float>](repeating: .zero, count: size * size)
        for t in 0..<indices.count / 3 {
            let p = (0..<3).map { uvs[Int(indices[t * 3 + $0])] * Float(size) }
            let area = (p[1].x - p[0].x) * (p[2].y - p[0].y) - (p[1].y - p[0].y) * (p[2].x - p[0].x)
            guard abs(area) > 1e-9 else { continue }
            let low = pointwiseMin(pointwiseMin(p[0], p[1]), p[2]) - 1, high = pointwiseMax(pointwiseMax(p[0], p[1]), p[2]) + 1
            let longest = (0..<3).map { k in let e = p[(k + 1) % 3] - p[k]; return (e * e).sum() }.max()!.squareRoot()
            for y in max(0, Int(low.y))...min(size - 1, Int(high.y)) {
                for x in max(0, Int(low.x))...min(size - 1, Int(high.x)) {
                    let q = SIMD2(Float(x) + 0.5, Float(y) + 0.5)
                    let a = ((p[1].x - q.x) * (p[2].y - q.y) - (p[1].y - q.y) * (p[2].x - q.x)) / area
                    let b = ((p[2].x - q.x) * (p[0].y - q.y) - (p[2].y - q.y) * (p[0].x - q.x)) / area
                    let share = SIMD3(a, b, 1 - a - b)
                    // Up to a pixel outside still counts, where nothing is inside.
                    let inside = min(0, share.min() * abs(area) / longest)
                    let n = y * size + x
                    guard inside > -1.5, inside > depth[n] else { continue }
                    (depth[n], owner[n], shares[n]) = (inside, Int32(t), share)
                }
            }
        }
        var pixels: [Int] = [], places: [SIMD3<Float>] = [], ways: [SIMD3<Float>] = []
        for n in owner.indices where owner[n] >= 0 {
            let share = shares[n].clamped(lowerBound: .zero, upperBound: .one), weights = share / share.sum()
            var place = SIMD3<Float>.zero, way = SIMD3<Float>.zero
            for k in 0..<3 {
                let corner = Int(corners[Int(indices[Int(owner[n]) * 3 + k])])
                place += mesh.positions[corner] * weights[k]
                way += normals[corner] * weights[k]
            }
            pixels.append(n)
            places.append(place)
            ways.append(MeshMath.unit(way))
        }
        let painted = try colors(places, ways)
        var out = [UInt8](repeating: 255, count: size * size * 4), isPainted = [Bool](repeating: false, count: size * size)
        var sum = SIMD3<Float>.zero
        for (n, color) in zip(pixels, painted) {
            for k in 0..<3 { out[n * 4 + k] = UInt8((min(max(color[k], 0), 1) * 255).rounded()) }
            isPainted[n] = true
            sum += color
        }
        let mean = (sum / Float(max(1, pixels.count))).clamped(lowerBound: .zero, upperBound: .one)
        var edge = pixels
        for _ in 0..<Self.padding {
            var next: [Int] = []
            for n in edge {
                for (step, isInside) in [(-1, n % size > 0), (1, n % size < size - 1), (-size, n >= size), (size, n < size * (size - 1))] where isInside && !isPainted[n + step] {
                    for k in 0..<3 { out[(n + step) * 4 + k] = out[n * 4 + k] }
                    isPainted[n + step] = true
                    next.append(n + step)
                }
            }
            edge = next
        }
        for n in isPainted.indices where !isPainted[n] { for k in 0..<3 { out[n * 4 + k] = UInt8((mean[k] * 255).rounded()) } }
        return PixelImage(width: size, height: size, rgba: out)
    }
}
