//
//  Quadric.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

/// How far a point is from a set of planes, squared and weighed: the sum can
/// be kept in ten numbers however many planes there are.
struct Quadric {
    private var xx = 0.0, xy = 0.0, xz = 0.0, yy = 0.0, yz = 0.0, zz = 0.0
    private var linear = SIMD3<Double>.zero
    private var constant = 0.0
    private(set) var weight = 0.0

    init() {}

    /// One plane, by its unit normal and a point on it.
    init(normal n: SIMD3<Double>, through p: SIMD3<Double>, weight: Double) {
        let d = -(n * p).sum()
        (xx, xy, xz) = (n.x * n.x * weight, n.x * n.y * weight, n.x * n.z * weight)
        (yy, yz, zz) = (n.y * n.y * weight, n.y * n.z * weight, n.z * n.z * weight)
        linear = n * d * weight
        constant = d * d * weight
        self.weight = weight
    }

    static func += (a: inout Quadric, b: Quadric) {
        a.xx += b.xx; a.xy += b.xy; a.xz += b.xz; a.yy += b.yy; a.yz += b.yz; a.zz += b.zz
        a.linear += b.linear
        a.constant += b.constant
        a.weight += b.weight
    }

    /// The weighed squared distance at a point.
    func error(at p: SIMD3<Double>) -> Double {
        let quadratic = p.x * (xx * p.x + 2 * xy * p.y + 2 * xz * p.z) + p.y * (yy * p.y + 2 * yz * p.z) + p.z * p.z * zz
        return max(0, quadratic + 2 * (linear * p).sum() + constant)
    }

    /// The point nearest all the planes, where they pin one down.
    var best: SIMD3<Double>? {
        let a = yy * zz - yz * yz, b = xz * yz - xy * zz, c = xy * yz - xz * yy
        let determinant = xx * a + xy * b + xz * c, size = (xx + yy + zz) / 3
        guard abs(determinant) > 1e-3 * size * size * size else { return nil }
        let d = xx * zz - xz * xz, e = xy * xz - xx * yz, f = xx * yy - xy * xy
        return -SIMD3(a * linear.x + b * linear.y + c * linear.z, b * linear.x + d * linear.y + e * linear.z,
                      c * linear.x + e * linear.y + f * linear.z) / determinant
    }
}
