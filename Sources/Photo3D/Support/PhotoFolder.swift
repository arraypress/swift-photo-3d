//
//  PhotoFolder.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

import Foundation
import UniformTypeIdentifiers

/// The photos in a folder.
enum PhotoFolder {
    static func photos(in folder: URL) -> [URL] {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? []
        return files.filter { UTType(filenameExtension: $0.pathExtension)?.conforms(to: .image) ?? false }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
    }
}
