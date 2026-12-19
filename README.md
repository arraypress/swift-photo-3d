# swift-photo-3d

Photos in, a textured 3D model out, on your Mac. Pure Swift and Apple frameworks: no Python, no
download, no key.

- **`SpinModeler`**: a round object from **one** photo. It measures the outline, works out where the
  camera was, turns the shape about its own middle and wraps the photo round it.
- **`PhotoCapture`**: anything from many photos, through Apple's Object Capture.
- **`FramePicker`**: the sharpest stills from a video, for `PhotoCapture`.
- **`MeshCleaner`**, **`MeshSimplifier`**, **`MeshPainter`**: tidy, slim down and texture a bare shape
  from anywhere else, such as another model or a scanner.
- **`ModelWriter`**: USDZ (Quick Look, AR), GLB (Blender, the web) and STL (3D printing).
- **`ModelInspector`**: a model's size and triangle count, and a picture of it from six sides.

```swift
import Photo3D

// One photo of a lamp, its background already cleared, at the photo's full frame.
let photo = try PhotoReader.read(cutoutURL)
let (model, report) = try SpinModeler.model(of: photo.image, named: "Lamp", focalLength35mm: photo.focalLength35mm,
                                            options: SpinOptions(height: 0.45, open: true))
try ModelWriter.write(model, to: URL(fileURLWithPath: "lamp.usdz"))
print(report.outlineMatch)   // 0.99: the turned shape fits the photo

// Sixty photos of a shoe.
let capture = try await PhotoCapture.model(from: folder, to: shoeURL, options: CaptureOptions(height: 0.14))
```

The command-line tool on top of it is `sculpt`.

## A round object from one photo

Works for anything that looks the same from every side. The library doesn't remove backgrounds;
hand it a cutout (swift-object-cutout makes one) and **don't crop it**, because the middle of the
frame is where the lens pointed and the perspective is worked out from there.

How it goes: the axis is found from rows whose two sides agree, so a handle doesn't pull it over;
the camera's tilt comes from how far the flat base and the rim bulge; each height then gets the
widest ring that stays inside the outline. `open: true` makes a cup or vase hollow, and a lamp a
shade with its stem carried up inside.

Checked against shapes of known size photographed by SceneKit (the test suite):

| What | Result |
|---|---|
| Plant pot, camera tilted 4°, 12°, 25° and 40° | tilt within 1°, radii within 2% |
| Cylinder well off the middle of a wide-angle photo | tilt within 1.5°, radius within 3% |
| Mug with a handle | body radius within 2%; the handle is left out and `lopsided` says so |
| Pot, phone turned 4° | straightened to within 0.3° |
| Ball (no flat base, so the tilt can't be measured) | within 8% |
| Real table lamp, one phone photo | 99% of the outline matched, 1 s |

What it can't do: the back is the front's picture again; light and shadow in the photo stay in the
colours; a square object comes out round (`outlineMatch` falls well below 0.95).

## Anything, from many photos

`PhotoCapture` wraps `PhotogrammetrySession`. Set `height` for a true size: Object Capture's own
scale is arbitrary unless the photos carry depth. The library measures the finished model and has it
written again at the right scale, because the bounding box the framework reports isn't in the file's
units. A file already at the output path is replaced only when the new one is whole.

Measured on one shoe whose true shape was known, 60 rendered photos at 2016×1512, `medium`, M3 Max,
given its true height:

| Source | Photos placed | Length, height and width against the truth | Time |
|---|---|---|---|
| Folder of photos | 60 of 60 | -3.2%, +1.9%, -1.9% | 40 s |
| Video of the same views, two of every three frames blurred | 60 of 60 | -1.7%, +0.6%, -0.1% | 45 s |

Two runs of the same photos differ by a percent or so. One object, perfect light and rendered photos: expect less from a phone in a living room. The
underside wasn't photographed and comes back smooth and the colour of the floor. In that video 57 of
the 60 stills chosen were sharp ones.

## A bare shape from somewhere else

```swift
var mesh = TriangleMesh(positions: corners, indices: triangles)
mesh = MeshCleaner.withHolesClosed(MeshCleaner.withoutCrumbs(mesh))
mesh = MeshSimplifier.simplify(mesh, to: 100_000)
mesh = MeshCleaner.withoutPinholes(mesh, narrowerThan: 0.05)
let part = try MeshPainter.paint(mesh, name: "Shoe", size: 4096) { places, normals in
    places.map { colour(at: $0) }          // sRGB, 0…1
}
```

`simplify` keeps a ball within 1.5% of its radius at a tenth of the triangles, and takes 750,000
triangles to 100,000 in about 3 s. `withoutPinholes` fills tunnels through thin walls and leaves wide
openings and thin strands alone. `MeshPainter` cuts the surface into nearly flat pieces, lays them out
on one texture and asks you for the colour at each pixel's place in space.

## Requirements

macOS 15, Swift 6.2. Object Capture needs an Apple silicon Mac (`PhotoCapture.isSupported`).

MIT.
