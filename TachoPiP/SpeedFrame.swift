import CoreMedia
import CoreVideo
import UIKit

/// Ein Bild der Tempoanzeige, gezeichnet als Videobild fuer das PiP-Fenster.
struct SpeedFrame {
    static let size = CGSize(width: 960, height: 540)

    var value: Int?
    var unit: String
    var alert: Bool

    func sampleBuffer() -> CMSampleBuffer? {
        let size = SpeedFrame.size
        let attributes: [String: Any] = [
            kCVPixelBufferCGImageCompatibilityKey as String: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String: true,
            kCVPixelBufferIOSurfacePropertiesKey as String: [String: Any]()
        ]
        var created: CVPixelBuffer?
        CVPixelBufferCreate(kCFAllocatorDefault, Int(size.width), Int(size.height),
                            kCVPixelFormatType_32BGRA, attributes as CFDictionary, &created)
        guard let buffer = created else { return nil }
        guard draw(into: buffer, size: size) else { return nil }

        var createdFormat: CMVideoFormatDescription?
        CMVideoFormatDescriptionCreateForImageBuffer(allocator: kCFAllocatorDefault, imageBuffer: buffer,
                                                     formatDescriptionOut: &createdFormat)
        guard let format = createdFormat else { return nil }

        var timing = CMSampleTimingInfo(duration: .invalid,
                                        presentationTimeStamp: CMClockGetTime(CMClockGetHostTimeClock()),
                                        decodeTimeStamp: .invalid)
        var createdSample: CMSampleBuffer?
        CMSampleBufferCreateReadyWithImageBuffer(allocator: kCFAllocatorDefault, imageBuffer: buffer,
                                                 formatDescription: format, sampleTiming: &timing,
                                                 sampleBufferOut: &createdSample)
        guard let sample = createdSample else { return nil }

        // Sofort anzeigen statt nach Zeitstempel
        if let list = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: true) as? [NSMutableDictionary],
           let first = list.first {
            first.setValue(true, forKey: kCMSampleAttachmentKey_DisplayImmediately as String)
        }
        return sample
    }

    private func draw(into buffer: CVPixelBuffer, size: CGSize) -> Bool {
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        guard let context = CGContext(
            data: CVPixelBufferGetBaseAddress(buffer),
            width: Int(size.width), height: Int(size.height),
            bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        ) else { return false }

        // UIKit zeichnet von oben nach unten
        context.translateBy(x: 0, y: size.height)
        context.scaleBy(x: 1, y: -1)
        UIGraphicsPushContext(context)
        defer { UIGraphicsPopContext() }

        context.setFillColor((alert ? Palette.alert : Palette.background).cgColor)
        context.fill(CGRect(origin: .zero, size: size))

        let number = value.map { String($0) } ?? "--"
        let caption = value == nil ? "GPS-Suche" : unit
        let captionColor = alert ? Palette.ink : (value == nil ? Palette.muted : Palette.go)
        text(number, font: .monospacedDigitSystemFont(ofSize: 400, weight: .bold), color: Palette.ink,
             centerX: size.width / 2, centerY: size.height * 0.41, maxWidth: size.width * 0.9)
        text(caption, font: .systemFont(ofSize: 96, weight: .semibold), color: captionColor,
             centerX: size.width / 2, centerY: size.height * 0.86, maxWidth: size.width * 0.9)
        return true
    }

    /// Zentriert nach Ziffernhoehe, nicht nach Zeilenhoehe.
    private func text(_ string: String, font: UIFont, color: UIColor,
                      centerX: CGFloat, centerY: CGFloat, maxWidth: CGFloat) {
        var font = font
        var width = (string as NSString).size(withAttributes: [.font: font]).width
        if width > maxWidth {
            font = font.withSize(font.pointSize * maxWidth / width)
            width = (string as NSString).size(withAttributes: [.font: font]).width
        }
        let baseline = centerY + font.capHeight / 2
        (string as NSString).draw(at: CGPoint(x: centerX - width / 2, y: baseline - font.ascender),
                                  withAttributes: [.font: font, .foregroundColor: color])
    }
}

enum Palette {
    static let background = UIColor(red: 0.055, green: 0.082, blue: 0.094, alpha: 1)
    static let surface = UIColor(red: 0.149, green: 0.204, blue: 0.227, alpha: 1)
    static let ink = UIColor(red: 0.949, green: 0.965, blue: 0.961, alpha: 1)
    static let muted = UIColor(red: 0.576, green: 0.647, blue: 0.671, alpha: 1)
    static let go = UIColor(red: 0.361, green: 0.878, blue: 0.690, alpha: 1)
    static let alert = UIColor(red: 0.851, green: 0.176, blue: 0.227, alpha: 1)
}
