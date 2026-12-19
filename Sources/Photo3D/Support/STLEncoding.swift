//
//  STLEncoding.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

import Foundation

/// A model's shape as binary STL: millimetres, Z up, as slicers expect.
enum STLEncoding {

    static func encode(_ model: Model3D) -> Data {
        var out = Data("Photo3D".utf8)
        out.append(Data(count: 80 - out.count))
        out.reserveCapacity(84 + model.triangleCount * 50)
        out.add(UInt32(model.triangleCount))
        for part in model.parts {
            for n in stride(from: 0, to: part.indices.count, by: 3) {
                let corners = (0..<3).map { printed(part.positions[Int(part.indices[n + $0])]) }
                for vector in [facing(corners)] + corners {
                    out.add(vector.x)
                    out.add(vector.y)
                    out.add(vector.z)
                }
                out.add(UInt16(0))
            }
        }
        return out
    }

    private static func printed(_ point: SIMD3<Float>) -> SIMD3<Float> {
        SIMD3(point.x * 1000, -point.z * 1000, point.y * 1000)
    }

    private static func facing(_ corners: [SIMD3<Float>]) -> SIMD3<Float> {
        let a = corners[1] - corners[0], b = corners[2] - corners[0]
        let x = a.y * b.z - a.z * b.y, y = a.z * b.x - a.x * b.z, z = a.x * b.y - a.y * b.x
        let length = (x * x + y * y + z * z).squareRoot()
        return length > 0 ? SIMD3(x / length, y / length, z / length) : .zero
    }
}
