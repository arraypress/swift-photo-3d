//
//  Projection.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

import Foundation

/// The pinhole arithmetic between a photo's rows and a turned object's rings.
enum Projection {

    /// A ring seen edge-on at `row`: how far below the camera it is, and how
    /// many units wide one pixel is there.
    static func ring(at row: Double, _ camera: CameraView) -> (drop: Double, unitsPerPixel: Double) {
        let below = atan((row - camera.centreRow) / camera.focal)
        let angle = camera.pitch + below
        return (tan(angle), cos(below) / cos(angle) / camera.focal)
    }

    /// The row a point on the axis, `drop` below the camera, lands on.
    static func row(ofDrop drop: Double, _ camera: CameraView) -> Double {
        point(drop: drop, radius: 0, angle: 0, camera).row
    }

    /// Where a point on a ring lands: pixels right of the axis, and the row.
    /// Angle 0 faces the camera; positive turns to the photo's right.
    static func point(drop: Double, radius: Double, angle: Double, _ camera: CameraView) -> (across: Double, row: Double) {
        let distance = 1 - radius * cos(angle)
        let depth = distance * cos(camera.pitch) + drop * sin(camera.pitch)
        let down = drop * cos(camera.pitch) - distance * sin(camera.pitch)
        return (camera.focal * radius * sin(angle) / depth, camera.centreRow + camera.focal * down / depth)
    }
}
