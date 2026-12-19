//
//  ModelFormat.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

import Foundation

/// The file formats a model can be written as.
public enum ModelFormat: String, CaseIterable, Sendable {
    /// Apple's: Quick Look, AR on an iPhone, RealityKit.
    case usdz
    /// glTF binary: Blender, the web, game engines.
    case glb
    /// Shape only, in millimetres: 3D printing.
    case stl
}
