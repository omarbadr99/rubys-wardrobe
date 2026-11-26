import CoreImage
import UIKit
import Vision

/// Lifts the subject out of a photo, the same on-device technology as
/// "Lift subject" in Photos. Free and offline.
enum BackgroundRemover {
    private static let context = CIContext()

    /// Returns the cutout on a transparent square. If Vision finds nothing
    /// (or runs in the Simulator, where it is not supported) the photo is
    /// returned as it is, so the import never fails.
    static func lift(_ image: UIImage) -> UIImage {
        let upright = image.scaled(maxSide: 1600)
        guard let cgImage = upright.cgImage else { return upright }
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        let request = VNGenerateForegroundInstanceMaskRequest()
        do {
            try handler.perform([request])
            guard let result = request.results?.first, !result.allInstances.isEmpty else {
                return upright.paddedSquare()
            }
            let buffer = try result.generateMaskedImage(
                ofInstances: result.allInstances,
                from: handler,
                croppedToInstancesExtent: true
            )
            let ciImage = CIImage(cvPixelBuffer: buffer)
            guard let output = context.createCGImage(ciImage, from: ciImage.extent) else {
                return upright.paddedSquare()
            }
            return UIImage(cgImage: output).paddedSquare().scaled(maxSide: 1200)
        } catch {
            return upright.paddedSquare()
        }
    }
}
