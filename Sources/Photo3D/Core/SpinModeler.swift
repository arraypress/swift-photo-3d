//
//  SpinModeler.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

import Foundation

/// A 3D model of a round object from one photo: anything that looks the
/// same from every side, such as a lamp, a vase, a bottle or a bowl.
///
/// The outline is measured and turned about its own middle, and the
/// photographed side is wrapped round it. No model is downloaded and
/// nothing is guessed at but the back, which is taken to look like the front.
///
/// ```swift
/// let (model, report) = try SpinModeler.model(of: cutout, named: "Lamp", options: SpinOptions(height: 0.45))
/// try ModelWriter.write(model, to: URL(fileURLWithPath: "lamp.usdz"))
/// ```
public enum SpinModeler {

    /// Turns the object in a cutout into a model.
    ///
    /// - Parameters:
    ///   - cutout: The photo with everything but the object clear, at the
    ///     photo's full frame: cropping it would hide where the lens pointed.
    ///   - name: The model's name.
    ///   - focalLength35mm: The lens the photo records; `options` overrides it.
    ///   - options: The object's height, and anything the photo gets wrong.
    /// - Throws: ``Photo3DError/noObject(_:)`` when there is no outline to measure.
    public static func model(of cutout: PixelImage, named name: String, focalLength35mm: Double? = nil,
                             options: SpinOptions = SpinOptions()) throws(Photo3DError) -> (model: Model3D, report: SpinReport) {
        // The lens, from the frame as shot: turning the picture enlarges it.
        let focal35 = options.focalLength35mm ?? focalLength35mm ?? LensMath.assumed35mm
        let focal = LensMath.pixels(focal35: focal35, width: cutout.width, height: cutout.height)

        // Stand the object up.
        var image = cutout, outline = try OutlineReading.outline(of: cutout), axis = AxisFit.fit(outline)
        let lean = atan(axis.slope)
        if abs(lean) > 0.15 * .pi / 180 {
            image = PixelSampling.upright(cutout, by: lean)
            outline = try OutlineReading.outline(of: image)
            axis = AxisFit.fit(outline)
        }
        let column = axis.column(at: Double(outline.top) + Double(outline.left.count) / 2)
        let (halfWidths, lopsided) = AxisFit.halfWidths(outline, about: axis)

        // Where the camera was, then the shape.
        let centreRow = Double(image.height) / 2
        let fitted = options.pitchDegrees == nil
            ? PitchFit.fit(outline: outline, halfWidths: halfWidths, axis: axis, focal: focal, centreRow: centreRow) : nil
        let camera = CameraView(focal: focal, centreRow: centreRow, pitch: options.pitchDegrees.map { $0 * .pi / 180 }
            ?? fitted.flatMap { $0.isBelievable ? $0.pitch : nil } ?? PitchFit.usual)
        let raw = TurnedHull.profile(halfWidths: halfWidths, top: outline.top, camera)
        guard raw.count > 2, let first = raw.first, let last = raw.last, last.drop > first.drop else {
            throw .noObject("The outline doesn't make a round object")
        }
        let units = last.drop - first.drop, widest = raw.map(\.radius).max() ?? 0
        let profile = ProfileSimplifier.simplify(
            ProfileSimplifier.smooth(raw, reach: 5, corner: widest * 0.03), tolerance: units * 0.0007)

        // The model, in metres.
        let scale = options.height / units
        let rings = profile.map { LatheBuilder.Ring(radius: $0.radius * scale, height: (last.drop - $0.drop) * scale) }
        let parts = try surfaces(of: image, axis: column, camera: camera, profile: profile, rings: rings, open: options.open)
        let model = Model3D(name: name, parts: parts)
        return (model, SpinReport(
            height: options.height, diameter: widest * 2 * scale,
            outlineMatch: OutlineMatch.share(profile: raw, outline: outline, axis: axis, camera),
            lopsided: lopsided, pitchDegrees: camera.pitch * 180 / .pi, baseError: fitted?.error,
            focalLength35mm: focal35, focalLengthKnown: (options.focalLength35mm ?? focalLength35mm) != nil,
            leanDegrees: lean * 180 / .pi, triangles: model.triangleCount))
    }

    /// The outside, the top and the base, or a shell when `open`.
    private static func surfaces(of image: PixelImage, axis: Double, camera: CameraView, profile: [ProfilePoint],
                                 rings: [LatheBuilder.Ring], open: Bool) throws(Photo3DError) -> [MeshPart] {
        let pixels = profile.map(\.radius).max()! * camera.focal
        let width = min(4096, max(512, Int(pixels * 2 * .pi / 256) * 256))

        func outside(_ range: ClosedRange<Int>, _ name: String) throws(Photo3DError) -> (part: MeshPart, picture: PixelImage) {
            let slice = Array(profile[range])
            let length = SurfaceUnwrap.lengths(slice).last! * camera.focal
            let picture = SurfaceUnwrap.texture(of: image, axis: axis, camera: camera, profile: slice, width: width,
                                                height: min(4096, max(64, Int(length / 64 + 1) * 64)))
            let material = Material(texture: try PictureEncoding.jpeg(picture))
            return (LatheBuilder.sweep(Array(rings[range]), name: name, material: material), picture)
        }

        /// The lid: what the photo shows of it from above, else the colour below it.
        func lid(_ n: Int, _ name: String, below picture: PixelImage) throws(Photo3DError) -> MeshPart {
            let seen = n == 0 && profile[n].drop > 0.02
            let material = seen
                ? Material(texture: try PictureEncoding.jpeg(SurfaceUnwrap.top(of: image, axis: axis, camera: camera, ring: profile[n], size: 512)))
                : Material(color: SurfaceUnwrap.mean(picture, rows: 0..<max(1, picture.height / 50)))
            return LatheBuilder.disc(radius: rings[n].radius, height: rings[n].height, name: name, material: material)
        }

        let end = rings.count - 1
        guard open else {
            let body = try outside(0...end, "Body")
            return [body.part, try lid(0, "Top", below: body.picture), base(rings[end], body.picture)]
        }

        let height = rings[0].height, wall = min(max(0.001, height * 0.012), rings[0].radius * 0.25)
        let step = HollowTop.step(in: rings)
        let shell = try outside(0...(step?.shade ?? end), step == nil ? "Outside" : "Shade")
        let outer = Array(rings[0...(step?.shade ?? end)])
        let inner = HollowTop.inside(of: outer, wall: wall, floor: step == nil)
        // Seen from above, the opening shows the inside's own colour.
        let seen = profile[0].drop > 0.05
        let lining = seen
            ? { let top = SurfaceUnwrap.top(of: image, axis: axis, camera: camera, ring: ProfilePoint(drop: profile[0].drop, radius: profile[0].radius * 0.85), size: 128)
                return SurfaceUnwrap.mean(top, rows: 0..<top.height) }()
            : SurfaceUnwrap.mean(shell.picture, rows: 0..<shell.picture.height)
        var parts = [shell.part, LatheBuilder.sweep(inner, name: "Inside", material: Material(color: lining))]
        let edge = Material(color: SurfaceUnwrap.mean(shell.picture, rows: 0..<max(1, shell.picture.height / 50)))
        if let lip = inner.last { parts.append(LatheBuilder.sweep([lip, outer[0]], name: "Rim", material: edge)) }
        guard let step else { return parts + [base(rings[end], shell.picture)] }

        // The shade's lower edge, then whatever it stands on, its stem carried
        // up inside so nothing floats.
        if let foot = inner.first, let edgeRing = outer.last {
            let colour = SurfaceUnwrap.mean(shell.picture, rows: max(0, shell.picture.height * 49 / 50)..<shell.picture.height)
            parts.append(LatheBuilder.sweep([edgeRing, foot], name: "Lower Rim", material: Material(color: colour)))
        }
        let body = try outside(step.stem...end, "Body")
        let neck = rings[step.stem], up = neck.height + (height - neck.height) * 0.6
        let stem = Material(color: SurfaceUnwrap.mean(body.picture, rows: 0..<max(1, body.picture.height / 60)))
        parts += [body.part,
                  LatheBuilder.sweep([.init(radius: 0, height: up), .init(radius: neck.radius, height: up), neck], name: "Stem", material: stem),
                  base(rings[end], body.picture)]
        return parts
    }

    /// The underside, which no photo of a standing object shows: the lowest
    /// colour above it, darkened.
    private static func base(_ ring: LatheBuilder.Ring, _ picture: PixelImage) -> MeshPart {
        let colour = SurfaceUnwrap.mean(picture, rows: max(0, picture.height * 49 / 50)..<picture.height) * 0.6
        return LatheBuilder.sweep([ring, .init(radius: 0, height: ring.height)], name: "Base", material: Material(color: colour))
    }
}
