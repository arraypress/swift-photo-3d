//
//  Outline.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

/// An object's left and right edges on every row of a cutout, in pixels.
public struct Outline: Sendable, Equatable {
    /// The picture's size the rows and columns are measured in.
    public let width: Int
    public let height: Int
    /// The first row of ``left`` and ``right``.
    public let top: Int
    /// The left edge of each row.
    public let left: [Double]
    /// The right edge of each row.
    public let right: [Double]
    /// The lowest covered row in each column, or -1 in an empty one.
    public let underside: [Double]
    /// The highest covered row in each column, or -1 in an empty one.
    public let crown: [Double]

    public init(width: Int, height: Int, top: Int, left: [Double], right: [Double], underside: [Double], crown: [Double]) {
        self.width = width
        self.height = height
        self.top = top
        self.left = left
        self.right = right
        self.underside = underside
        self.crown = crown
    }
}
