//
//  ModelFacts.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

/// What is in a model file.
public struct ModelFacts: Sendable, Equatable, Codable {
    /// Width, height and depth, in the file's units: metres for a USDZ.
    public let size: [Double]
    public let triangles: Int
    public let vertices: Int
    public let materials: Int
    public let textures: Int
}
