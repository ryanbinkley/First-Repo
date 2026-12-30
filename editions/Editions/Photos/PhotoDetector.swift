import CoreGraphics
import CoreML
import CoreVideo
import EditionsCore
import Foundation
import Vision

/// What Apple's Vision finds in a photo, for `PhotoLab`: the faces, how sharp each is, where the eye goes, people's
/// whole bodies, cats and dogs, the objects that stand out, and text. In a file of its own, with nothing of the
/// screen's in it, so a Mac can run the same code on a photo a framing went wrong on
/// (`scripts/photo_detections.py`). When what Vision is asked changes, bump `PhotoLab.version`.
enum PhotoDetector {
    /// Faces (with how sharp each is), the attention map, the edge grid, bodies, animals, objects and text, on
    /// the photo at 1024 pixels. The last four are each asked for on their own: one that fails leaves the rest.
    /// `crowd`: the caption is about people (`PhotoAnalysis.captionCrowd`); if too few faces are found, they're
    /// looked for again in the photo's parts (`partFaces`).
    /// `onCPU`: without the graphics chip, which iOS keeps from an app in the background; there, nothing is returned if
    /// any of them fails, so what's kept is never half of what's in the photo.
    static func detect(_ photo: CGImage, crowd: Bool = false, onCPU: Bool = false) -> Detections? {
        guard let image = scaled(photo, longest: 1024) else { return nil }
        let faces = VNDetectFaceRectanglesRequest()
        let attention = VNGenerateAttentionBasedSaliencyImageRequest()
        let handler = VNImageRequestHandler(cgImage: image, orientation: .up, options: [:])
        func ask(_ request: VNRequest) -> Bool { perform([request], handler, onCPU: onCPU) }
        guard perform([faces, attention], handler, onCPU: onCPU) else { return nil }
        let W = Double(image.width), H = Double(image.height)
        var list: [Detections.Face] = []
        for o in faces.results ?? [] {
            let b: CGRect = o.boundingBox
            // Vision measures from the bottom-left; the analysis from the top-left.
            let x = Double(b.minX), y = 1 - Double(b.maxY), w = Double(b.width), h = Double(b.height)
            let crop = CGRect(x: x * W, y: y * H, width: w * W, height: h * H).integral
            let sharp: Double = PhotoAnalysis.sharpness(gray: gray(image, crop: crop, width: 64, height: 64), size: 64)
            list.append(Detections.Face(x: x, y: y, w: w, h: h, confidence: Double(o.confidence), sharpness: sharp))
        }
        // How wide a close-up's whole head is, from the outline of the people (feedback #178: the screen's side cut
        // off the back of a head that the face finder's box leaves out).
        if list.contains(where: { $0.w >= AnalysisSettings.standard.bigFace }) {
            if let mask = outline(handler, onCPU: onCPU) {
                for k in list.indices where list[k].w >= AnalysisSettings.standard.bigFace {
                    list[k].head = PhotoAnalysis.headSpan(mask: mask.values, columns: mask.columns, rows: mask.rows, face: list[k])
                }
            } else if onCPU {
                return nil
            }
        }
        if crowd, list.count < AnalysisSettings.standard.crowdCount {
            for f in partFaces(photo, onCPU: onCPU) where !list.contains(where: { $0.covers(f.x + f.w / 2, f.y + f.h / 2) }) {
                list.append(f)
            }
        }
        var map: (values: [Double], columns: Int, rows: Int) = ([], 0, 0)
        if let buffer = attention.results?.first?.pixelBuffer {
            map = read(buffer)
        }
        let gw = 192
        let gh = max(3, Int((Double(gw) * H / W).rounded()))
        let edges = PhotoAnalysis.edgeGrid(gray: gray(image, crop: nil, width: gw, height: gh), width: gw, height: gh)
        var out = Detections(faces: list, saliency: map.values, columns: map.columns, rows: map.rows, edges: edges)
        // Plain bars along its sides, and, if it's pictures put side by side, each big face's picture: on the
        // photo at 1024 pixels, so a thin gutter between pictures isn't lost.
        let full: [UInt8] = gray(image, crop: nil, width: image.width, height: image.height)
        out.padding = PhotoAnalysis.padding(gray: full, width: image.width, height: image.height) ?? []
        out.cells = PhotoAnalysis.cells(gray: full, width: image.width, height: image.height, faces: list)

        let people = VNDetectHumanRectanglesRequest()
        people.upperBodyOnly = false
        if ask(people) {
            out.bodies = (people.results ?? []).map { thing($0.boundingBox, $0.confidence) }
        } else if onCPU {
            return nil
        }
        let animals = VNRecognizeAnimalsRequest()
        if ask(animals) {
            out.animals = (animals.results ?? []).map { o in
                thing(o.boundingBox, o.confidence, o.labels.first?.identifier ?? "")
            }
        } else if onCPU {
            return nil
        }
        let objectness = VNGenerateObjectnessBasedSaliencyImageRequest()
        if ask(objectness) {
            let objects: [VNRectangleObservation] = objectness.results?.first?.salientObjects ?? []
            out.objects = objects.map { thing($0.boundingBox, $0.confidence) }
        } else if onCPU {
            return nil
        }
        let text = VNDetectTextRectanglesRequest()
        if ask(text) {
            out.text = (text.results ?? []).map { thing($0.boundingBox, $0.confidence) }
        } else if onCPU {
            return nil
        }
        // With large text, Vision's text reader too: it finds big display type that the text finder can miss,
        // so the framing doesn't cut it in the middle of a word (feedback #28). And in a photo with no faces, where
        // lettering may be what the eye goes to: the text finder missed a long word, and the iPad's deck cut it
        // (feedback #163). Only then: reading is slower than finding.
        // There, only big, clear words count, so a pattern read as a letter or two isn't lettering.
        let big: Double = AnalysisSettings.standard.letterHeight
        let bigFound: Bool = out.text.contains { $0.h >= big }
        if bigFound || out.faces.isEmpty {
            let reader = VNRecognizeTextRequest()
            reader.recognitionLevel = .accurate
            reader.usesLanguageCorrection = false
            reader.minimumTextHeight = Float(big * 0.6)
            if ask(reader) {
                var read: [VNRecognizedTextObservation] = reader.results ?? []
                if !bigFound {
                    read = read.filter { o in
                        let word: String = o.topCandidates(1).first?.string ?? ""
                        return Double(o.boundingBox.height) >= big && o.confidence >= 0.5
                            && word.filter { $0.isLetter }.count >= 3
                    }
                }
                out.lines = read.map { thing($0.boundingBox, $0.confidence) }
            } else if onCPU {
                return nil
            }
        }
        return out
    }

    /// Faces too small to find in the photo at 1024 pixels, looked for in its parts, each at up to 1024 pixels
    /// from the photo as downloaded (feedback #149: a line of travelers far off, the caption about them, no face
    /// found in the whole photo). Three parts across and two down (two across and three down if it's tall),
    /// overlapping by a sixth; a face found twice where they overlap counts once.
    private static func partFaces(_ photo: CGImage, onCPU: Bool) -> [Detections.Face] {
        let W = Double(photo.width), H = Double(photo.height)
        let across: Int = W >= H ? 3 : 2, down: Int = W >= H ? 2 : 3
        let tw: Double = W / Double(across), th: Double = H / Double(down)
        let ox: Double = tw / 6, oy: Double = th / 6
        var out: [Detections.Face] = []
        for row in 0..<down {
            for col in 0..<across {
                let x0: Double = max(0, Double(col) * tw - ox), y0: Double = max(0, Double(row) * th - oy)
                let x1: Double = min(W, Double(col + 1) * tw + ox), y1: Double = min(H, Double(row + 1) * th + oy)
                let rect = CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0).integral
                guard let part = photo.cropping(to: rect), let image = scaled(part, longest: 1024) else { continue }
                let faces = VNDetectFaceRectanglesRequest()
                let handler = VNImageRequestHandler(cgImage: image, orientation: .up, options: [:])
                guard perform([faces], handler, onCPU: onCPU) else { continue }
                let pw = Double(image.width), ph = Double(image.height)
                for o in faces.results ?? [] {
                    let b: CGRect = o.boundingBox
                    let bx = Double(b.minX), by = 1 - Double(b.maxY), bw = Double(b.width), bh = Double(b.height)
                    let crop = CGRect(x: bx * pw, y: by * ph, width: bw * pw, height: bh * ph).integral
                    let sharp: Double = PhotoAnalysis.sharpness(gray: gray(image, crop: crop, width: 64, height: 64), size: 64)
                    let rw = Double(rect.width), rh = Double(rect.height)
                    let f = Detections.Face(x: (Double(rect.minX) + bx * rw) / W, y: (Double(rect.minY) + by * rh) / H,
                                            w: bw * rw / W, h: bh * rh / H, confidence: Double(o.confidence),
                                            sharpness: sharp)
                    if !out.contains(where: { $0.covers(f.x + f.w / 2, f.y + f.h / 2) }) { out.append(f) }
                }
            }
        }
        return out
    }

    /// Whether Vision could do these. `onCPU`: each stage of the work on the processor, where Vision can.
    private static func perform(_ requests: [VNRequest], _ handler: VNImageRequestHandler, onCPU: Bool) -> Bool {
        if onCPU {
            for request in requests {
                guard let stages = try? request.supportedComputeStageDevices else { continue }
                for (stage, devices) in stages {
                    let cpu: MLComputeDevice? = devices.first { device in
                        if case .cpu = device { return true }
                        return false
                    }
                    if let cpu { request.setComputeDevice(cpu, for: stage) }
                }
            }
        }
        return (try? handler.perform(requests)) != nil
    }

    /// A box Vision found, measured from the top-left as the analysis does (Vision measures from the bottom-left).
    private static func thing(_ b: CGRect, _ confidence: VNConfidence, _ label: String = "") -> Detections.Thing {
        Detections.Thing(x: Double(b.minX), y: 1 - Double(b.maxY), w: Double(b.width), h: Double(b.height),
                         confidence: Double(confidence), label: label)
    }

    /// The picture at no more than `longest` pixels on its longest side.
    private static func scaled(_ image: CGImage, longest: Int) -> CGImage? {
        let k: Double = min(1, Double(longest) / Double(max(image.width, image.height)))
        let w = max(1, Int(Double(image.width) * k)), h = max(1, Int(Double(image.height) * k))
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.interpolationQuality = .high
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        return ctx.makeImage()
    }

    /// A part of the picture (or all of it), in grey, at `width` by `height`, row by row from the top.
    private static func gray(_ image: CGImage, crop: CGRect?, width: Int, height: Int) -> [UInt8] {
        var pixels = [UInt8](repeating: 0, count: width * height)
        let source: CGImage = crop.flatMap { image.cropping(to: $0) } ?? image
        pixels.withUnsafeMutableBytes { raw in
            guard let ctx = CGContext(data: raw.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                      bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(),
                                      bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return }
            ctx.interpolationQuality = .medium
            ctx.draw(source, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        return pixels
    }

    /// The outline of the people in the photo, 0 to 255, row by row from the top.
    static func outline(_ handler: VNImageRequestHandler, onCPU: Bool = false) -> (values: [UInt8], columns: Int, rows: Int)? {
        let people = VNGeneratePersonSegmentationRequest()
        people.qualityLevel = .balanced
        people.outputPixelFormat = kCVPixelFormatType_OneComponent8
        guard perform([people], handler, onCPU: onCPU), let buffer = people.results?.first?.pixelBuffer,
              CVPixelBufferGetPixelFormatType(buffer) == kCVPixelFormatType_OneComponent8 else { return nil }
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(buffer) else { return nil }
        let w = CVPixelBufferGetWidth(buffer), h = CVPixelBufferGetHeight(buffer)
        let perRow = CVPixelBufferGetBytesPerRow(buffer)
        var out: [UInt8] = []
        out.reserveCapacity(w * h)
        for y in 0..<h {
            let row = base.advanced(by: y * perRow).assumingMemoryBound(to: UInt8.self)
            out.append(contentsOf: UnsafeBufferPointer(start: row, count: w))
        }
        return (out, w, h)
    }

    /// Vision's attention map (a small grey picture of floats), row by row from the top.
    private static func read(_ buffer: CVPixelBuffer) -> (values: [Double], columns: Int, rows: Int) {
        guard CVPixelBufferGetPixelFormatType(buffer) == kCVPixelFormatType_OneComponent32Float else { return ([], 0, 0) }
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(buffer) else { return ([], 0, 0) }
        let w = CVPixelBufferGetWidth(buffer), h = CVPixelBufferGetHeight(buffer)
        let perRow = CVPixelBufferGetBytesPerRow(buffer)
        var out = [Double](repeating: 0, count: w * h)
        for y in 0..<h {
            let row = base.advanced(by: y * perRow).assumingMemoryBound(to: Float32.self)
            for x in 0..<w {
                out[y * w + x] = Double(row[x])
            }
        }
        return (out, w, h)
    }
}
