//
//  OutlineReading.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

/// Reads an object's edges off a cutout's alpha.
enum OutlineReading {

    /// The outline, edges placed between pixels where the alpha crosses half.
    ///
    /// - Throws: ``Photo3DError/noObject(_:)`` when fewer than 40 rows hold
    ///   anything, or the object runs off the top or bottom of the photo.
    static func outline(of image: PixelImage) throws(Photo3DError) -> Outline {
        let width = image.width, height = image.height
        func alpha(_ x: Int, _ y: Int) -> Double { Double(image.rgba[(y * width + x) * 4 + 3]) / 255 }
        var rows: [(left: Double, right: Double)?] = []
        var ends: [(left: Int, right: Int)?] = []
        rows.reserveCapacity(height)
        for y in 0..<height {
            guard let first = (0..<width).first(where: { alpha($0, y) >= 0.5 }),
                  let last = (0..<width).last(where: { alpha($0, y) >= 0.5 }) else { rows.append(nil); ends.append(nil); continue }
            let before = first > 0 ? alpha(first - 1, y) : 0, after = last < width - 1 ? alpha(last + 1, y) : 0
            ends.append((first, last))
            rows.append((Double(first) + 0.5 - crossing(before, alpha(first, y)), Double(last) + 0.5 + crossing(after, alpha(last, y))))
        }
        // The tallest unbroken run of rows: a speck above or below is not the object.
        var best = 0..<0, start = 0
        for y in 0...height where y == height || rows[y] == nil {
            if y - start > best.count { best = start..<y }
            start = y + 1
        }
        guard best.count >= 40 else { throw .noObject("There's nothing big enough to measure in the cutout") }
        guard best.lowerBound > 0, best.upperBound < height else {
            throw .noObject("The object runs off the edge of the photo; its whole outline has to show")
        }
        let run = rows[best].map { $0! }
        // Each column's first and last covered pixel, within that run only.
        var underside = [Double](repeating: -1, count: width), crown = underside
        for y in best {
            guard let (first, last) = ends[y] else { continue }
            for x in first...last where alpha(x, y) >= 0.5 {
                if crown[x] < 0 { crown[x] = Double(y) }
                underside[x] = Double(y + 1)
            }
        }
        return Outline(width: width, height: height, top: best.lowerBound, left: run.map(\.left), right: run.map(\.right),
                       underside: underside, crown: crown)
    }

    /// How far from an inside pixel's middle towards its outside neighbour
    /// the alpha reaches half.
    static func crossing(_ outside: Double, _ inside: Double) -> Double {
        inside > outside ? min(1, max(0, (inside - 0.5) / (inside - outside))) : 0.5
    }
}
