//
//  HollowTop.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

import Foundation

/// Opens the top part of a turned object out into a thin-walled shell.
enum HollowTop {

    typealias Ring = LatheBuilder.Ring

    /// Where a wide top ends and something much narrower carries on below it
    /// — a lampshade over its stem — as the shade's last ring and the stem's
    /// first. `nil` when the object is one vessel.
    static func step(in rings: [Ring]) -> (shade: Int, stem: Int)? {
        guard let first = rings.first, let last = rings.last else { return nil }
        let height = first.height - last.height
        for n in rings.indices where first.height - rings[n].height > height * 0.08 {
            for m in (n + 1)..<max(n + 1, rings.count) {
                guard rings[n].height - rings[m].height < height * 0.03 else { break }
                if rings[m].radius < rings[n].radius * 0.55 {
                    // The widest ring just above the drop is the shade's edge.
                    return (n, m)
                }
            }
        }
        return nil
    }

    /// The inside of a vessel, floor first and rim last, `wall` in from the outside.
    static func inside(of outside: [Ring], wall: Double, floor: Bool) -> [Ring] {
        guard outside.count > 1, let base = outside.last else { return [] }
        var inner: [Ring] = []
        for n in outside.indices {
            let a = outside[max(0, n - 1)], b = outside[min(outside.count - 1, n + 1)]
            let across = b.radius - a.radius, down = a.height - b.height, length = max(1e-12, hypot(across, down))
            // Inwards, square to the wall; the rim and an open foot stay level.
            let level = n == 0 || (n == outside.count - 1 && !floor)
            let ring = Ring(radius: outside[n].radius - wall * (level ? 1 : down / length),
                            height: outside[n].height - (level ? 0 : wall * across / length))
            if floor, ring.height < base.height + wall { break }
            if ring.radius > 1e-4 { inner.append(ring) }
        }
        if floor, let lowest = inner.last {
            if lowest.height > base.height + wall { inner.append(Ring(radius: lowest.radius, height: base.height + wall)) }
            inner.append(Ring(radius: 0, height: base.height + wall))
        }
        return inner.reversed()
    }
}
