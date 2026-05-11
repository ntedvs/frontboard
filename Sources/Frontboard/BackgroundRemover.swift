import AppKit
import CoreImage
import CoreML
import Vision

/// Runs background removal on an NSImage and returns an image with a transparent background.
///
/// Strategy: try a Core ML model bundled as `BGRemover.mlmodelc` in Resources. If absent,
/// fall back to Vision's `VNGenerateForegroundInstanceMaskRequest` (macOS 14+), which is
/// surprisingly good for many subjects and ships with the OS.
actor BackgroundRemover {
    private lazy var model: VNCoreMLModel? = {
        guard let url = Bundle.main.url(forResource: "BGRemover", withExtension: "mlmodelc"),
              let mlModel = try? MLModel(contentsOf: url) else {
            return nil
        }
        return try? VNCoreMLModel(for: mlModel)
    }()

    func remove(image: NSImage) async -> NSImage? {
        guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        let ciImage = CIImage(cgImage: cgImage)

        if let mask = await runCoreMLMask(on: cgImage) ?? runVisionMask(on: cgImage) {
            return apply(mask: mask, to: ciImage)
        }
        return nil
    }

    private func runCoreMLMask(on cgImage: CGImage) async -> CIImage? {
        guard let model else { return nil }
        return await withCheckedContinuation { cont in
            let request = VNCoreMLRequest(model: model) { req, _ in
                guard let result = req.results?.first as? VNPixelBufferObservation else {
                    cont.resume(returning: nil); return
                }
                cont.resume(returning: CIImage(cvPixelBuffer: result.pixelBuffer))
            }
            request.imageCropAndScaleOption = .scaleFill
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            try? handler.perform([request])
        }
    }

    private func runVisionMask(on cgImage: CGImage) -> CIImage? {
        guard #available(macOS 14.0, *) else { return nil }
        let request = VNGenerateForegroundInstanceMaskRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        do {
            try handler.perform([request])
            guard let result = request.results?.first else { return nil }
            let pixelBuffer = try result.generateScaledMaskForImage(forInstances: result.allInstances, from: handler)
            return CIImage(cvPixelBuffer: pixelBuffer)
        } catch {
            return nil
        }
    }

    private func apply(mask: CIImage, to image: CIImage) -> NSImage? {
        let scaled = mask.transformed(by: CGAffineTransform(
            scaleX: image.extent.width / mask.extent.width,
            y: image.extent.height / mask.extent.height
        ))
        let filter = CIFilter(name: "CIBlendWithMask")!
        filter.setValue(image, forKey: kCIInputImageKey)
        filter.setValue(CIImage.empty(), forKey: kCIInputBackgroundImageKey)
        filter.setValue(scaled, forKey: kCIInputMaskImageKey)
        guard let output = filter.outputImage else { return nil }

        let context = CIContext()
        guard let cg = context.createCGImage(output, from: image.extent) else { return nil }
        return NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
    }
}
