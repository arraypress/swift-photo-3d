//
//  AxisFit.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

/// Finds the line a round object is turned about.
enum AxisFit {

    /// The axis as `column = offset + slope * row`.
    struct Line: Equatable, Sendable {
        var offset: Double
        var slope: Double
        func column(at row: Double) -> Double { offset + slope * row }
    }

    /// The line most rows' middles agree on.
    ///
    /// Not an average: a handle moves the middle of every row it is on, each
    /// by a different amount, while the rows without it agree exactly. A
    /// straight handle's rows agree with each other too, so the rows at the
    /// foot, where handles do not reach, count for more.
    static func fit(_ outline: Outline) -> Line {
        let count = outline.left.count
        let middles = (0..<count).map { (outline.left[$0] + outline.right[$0]) / 2 }
        let widest = (0..<count).map { outline.right[$0] - outline.left[$0] }.max() ?? 1
        let tolerance = max(0.75, widest * 0.004)
        let probes = stride(from: 0, to: count, by: max(1, count / 60)).map { $0 }
        let judges = stride(from: 0, to: count, by: max(1, count / 400)).map { $0 }
        func weight(_ row: Int) -> Int { row >= count * 22 / 25 ? 6 : row < count / 12 ? 2 : 1 }
        var best = (agree: -1, line: Line(offset: middles[count / 2], slope: 0))
        for (n, a) in probes.enumerated() {
            for b in probes[(n + 1)...] where b - a >= count / 6 {
                let slope = (middles[b] - middles[a]) / Double(b - a)
                guard abs(slope) < 0.18 else { continue }   // ten degrees
                let offset = middles[a] - slope * Double(a)
                let agree = judges.reduce(0) { abs(middles[$1] - offset - slope * Double($1)) <= tolerance ? $0 + weight($1) : $0 }
                if agree > best.agree { best = (agree, Line(offset: offset, slope: slope)) }
            }
        }
        // Least squares over the rows that agreed.
        let rows = (0..<count).filter { abs(middles[$0] - best.line.column(at: Double($0))) <= tolerance }
        let n = Double(rows.count)
        guard n >= 2 else { return shifted(best.line, by: outline.top) }
        let meanRow = rows.reduce(0) { $0 + Double($1) } / n, meanMiddle = rows.reduce(0) { $0 + middles[$1] } / n
        let spread = rows.reduce(0) { $0 + (Double($1) - meanRow) * (Double($1) - meanRow) }
        let slope = spread > 0 ? rows.reduce(0) { $0 + (Double($1) - meanRow) * (middles[$1] - meanMiddle) } / spread : 0
        return shifted(Line(offset: meanMiddle - slope * meanRow, slope: slope), by: outline.top)
    }

    /// A line in outline rows as one in picture rows (whose middles sit at .5).
    private static func shifted(_ line: Line, by top: Int) -> Line {
        Line(offset: line.offset - line.slope * (Double(top) + 0.5), slope: line.slope)
    }

    /// Each row's distance from the axis to the edge, and the share of rows
    /// whose sides disagree by more than 4 %.
    ///
    /// Where they disagree the nearer side is the body and the further one a
    /// handle, a spout or a reflection; where they agree, their mean.
    static func halfWidths(_ outline: Outline, about axis: Line) -> (values: [Double], lopsided: Double) {
        var off = 0
        let values = outline.left.indices.map { n -> Double in
            let middle = axis.column(at: Double(outline.top + n) + 0.5)
            let left = max(0, middle - outline.left[n]), right = max(0, outline.right[n] - middle)
            guard abs(left - right) > max(2, 0.04 * max(left, right)) else { return (left + right) / 2 }
            off += 1
            return min(left, right)
        }
        return (values, Double(off) / Double(max(1, values.count)))
    }
}
