//
//  Model3D.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

/// A finished model: the parts that make it up.
public struct Model3D: Sendable, Equatable {
    public var name: String
    public var parts: [MeshPart]

    public init(name: String, parts: [MeshPart]) {
        self.name = name
        self.parts = parts
    }
}
