import CoreImage
import CoreImage.CIFilterBuiltins
import SwiftUI
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

struct QRCodeView: View {
    let payload: String
    var size: CGFloat = 168

    private let context = CIContext()

    var body: some View {
        Group {
            if let image = generateImage() {
                image
                    .interpolation(.none)
                    .resizable()
                    .scaledToFit()
                    .frame(width: size, height: size)
                    .padding(12)
                    .background(.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(.separator.opacity(0.35), lineWidth: 1)
                    )
            } else {
                ContentUnavailableView("qr.generation_failed", systemImage: "qrcode")
                    .frame(width: size, height: size)
            }
        }
        .accessibilityLabel("qr.accessibility_label")
    }

    private func generateImage() -> Image? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(payload.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: 8, y: 8))
        guard let cgImage = context.createCGImage(scaled, from: scaled.extent) else { return nil }
        #if os(iOS)
        return Image(uiImage: UIImage(cgImage: cgImage))
        #elseif os(macOS)
        return Image(nsImage: NSImage(cgImage: cgImage, size: NSSize(width: size, height: size)))
        #endif
    }
}
