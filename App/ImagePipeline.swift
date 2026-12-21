import CoreImage
import Photos
import UIKit

enum ImagePipeline {
    static let context = CIContext(options: [.useSoftwareRenderer: false])

    // MARK: 基础转换

    static func normalized(_ image: UIImage) -> UIImage {
        if image.imageOrientation == .up { return image }
        let renderer = UIGraphicsImageRenderer(size: image.size)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }
    }

    static func crop(_ image: UIImage, aspect: CGFloat) -> UIImage {
        let img = normalized(image)
        let w = img.size.width
        let h = img.size.height
        guard w > 0, h > 0 else { return img }
        var cropRect = CGRect(x: 0, y: 0, width: w, height: h)
        if w / h > aspect {
            let newW = h * aspect
            cropRect = CGRect(x: (w - newW) / 2, y: 0, width: newW, height: h)
        } else {
            let newH = w / aspect
            cropRect = CGRect(x: 0, y: (h - newH) / 2, width: w, height: newH)
        }
        let scale = img.scale
        let pixelRect = CGRect(x: cropRect.origin.x * scale,
                               y: cropRect.origin.y * scale,
                               width: cropRect.width * scale,
                               height: cropRect.height * scale)
        guard let cg = img.cgImage?.cropping(to: pixelRect) else { return img }
        return UIImage(cgImage: cg, scale: scale, orientation: .up)
    }

    private static func render(_ ci: CIImage, extent: CGRect) -> UIImage? {
        guard let cg = context.createCGImage(ci, from: extent) else { return nil }
        return UIImage(cgImage: cg)
    }

    private static func apply(_ name: String, _ image: CIImage,
                              _ params: [String: Any]) -> CIImage {
        guard let filter = CIFilter(name: name) else { return image }
        filter.setValue(image, forKey: kCIInputImageKey)
        for (key, value) in params {
            filter.setValue(value, forKey: key)
        }
        return filter.outputImage ?? image
    }

    // MARK: 滤镜 + pad + 编辑微调

    static func process(_ image: UIImage,
                        filter: FilterDef,
                        strength: Double,
                        padX: Double,
                        padY: Double,
                        settings: SettingsStore) -> UIImage {
        let base = normalized(image)
        guard let cg = base.cgImage else { return base }
        let original = CIImage(cgImage: cg)
        let extent = original.extent
        var ci = original

        // 白平衡（温度/色调）
        if abs(filter.temperature - 6500) > 1 || abs(filter.tint) > 0.1 {
            ci = apply("CITemperatureAndTint", ci, [
                "inputNeutral": CIVector(x: CGFloat(filter.temperature), y: CGFloat(filter.tint)),
                "inputTargetNeutral": CIVector(x: 6500, y: 0)
            ])
        }
        // pad：横轴浓度（饱和+对比），纵轴影调（亮度+高光）
        let saturation = filter.saturation * (1.0 + padX * 0.5) * (1.0 + settings.editSaturation * 0.6)
        let contrast = filter.contrast * (1.0 + padX * 0.18) * (1.0 + settings.editContrast * 0.35)
        let brightness = filter.brightness + padY * 0.06
        ci = apply("CIColorControls", ci, [
            kCIInputSaturationKey: saturation,
            kCIInputContrastKey: contrast,
            kCIInputBrightnessKey: brightness
        ])
        let highlights = min(max(filter.highlights + padY * 0.15, 0.3), 1.0)
        ci = apply("CIHighlightShadowAdjust", ci, [
            "inputHighlightAmount": highlights,
            "inputShadowAmount": filter.shadows
        ])
        if abs(filter.hueDegrees) > 0.1 {
            ci = apply("CIHueAdjust", ci, [
                kCIInputAngleKey: filter.hueDegrees * Double.pi / 180.0
            ])
        }
        if filter.mono {
            let c = filter.monoColor
            ci = apply("CIColorMonochrome", ci, [
                kCIInputColorKey: CIColor(red: CGFloat(c.0), green: CGFloat(c.1), blue: CGFloat(c.2)),
                kCIInputIntensityKey: filter.monoIntensity
            ])
        }
        // 编辑：冷暖 / 青品
        if abs(settings.editTemperature) > 0.01 || abs(settings.editTint) > 0.01 {
            let temp = 6500 + settings.editTemperature * 2500
            let tint = settings.editTint * 60
            ci = apply("CITemperatureAndTint", ci, [
                "inputNeutral": CIVector(x: CGFloat(temp), y: CGFloat(tint)),
                "inputTargetNeutral": CIVector(x: 6500, y: 0)
            ])
        }
        if settings.editSharpness > 0.01 {
            ci = apply("CISharpenLuminance", ci, [
                kCIInputSharpnessKey: settings.editSharpness * 1.2
            ])
        }
        if filter.vignette > 0.01 {
            ci = apply("CIVignette", ci, [
                kCIInputIntensityKey: filter.vignette * 1.6,
                kCIInputRadiusKey: max(extent.width, extent.height) * 0.75
            ])
        }
        if filter.grain > 0.01, let grain = grainImage(extent: extent, amount: filter.grain) {
            ci = apply("CISourceOverCompositing", grain, [
                kCIInputBackgroundImageKey: ci
            ])
        }
        // 强度混合
        if strength < 0.999 {
            ci = apply("CIDissolveTransition", original, [
                kCIInputTargetImageKey: ci,
                kCIInputTimeKey: min(max(strength, 0), 1)
            ])
        }
        return render(ci.cropped(to: extent), extent: extent) ?? base
    }

    private static func grainImage(extent: CGRect, amount: Double) -> CIImage? {
        guard let random = CIFilter(name: "CIRandomGenerator")?.outputImage else { return nil }
        var grain = random.cropped(to: extent)
        grain = apply("CIColorControls", grain, [
            kCIInputSaturationKey: 0.0,
            kCIInputContrastKey: 1.0,
            kCIInputBrightnessKey: 0.0
        ])
        let alpha = min(max(amount, 0), 1) * 0.16
        grain = apply("CIColorMatrix", grain, [
            "inputAVector": CIVector(x: 0, y: 0, z: 0, w: CGFloat(alpha))
        ])
        return grain
    }

    // MARK: 多帧合成

    static func averageBlend(_ images: [UIImage]) -> UIImage? {
        guard let first = images.first else { return nil }
        if images.count == 1 { return normalized(first) }
        let base = normalized(first)
        guard let baseCG = base.cgImage else { return base }
        let extent = CIImage(cgImage: baseCG).extent
        let scale = 1.0 / Double(images.count)
        var acc: CIImage?
        for image in images {
            let img = crop(normalized(image), aspect: extent.width / extent.height)
            guard let cg = img.cgImage else { continue }
            var ci = CIImage(cgImage: cg)
            ci = apply("CIColorMatrix", ci, [
                "inputRVector": CIVector(x: CGFloat(scale), y: 0, z: 0, w: 0),
                "inputGVector": CIVector(x: 0, y: CGFloat(scale), z: 0, w: 0),
                "inputBVector": CIVector(x: 0, y: 0, z: CGFloat(scale), w: 0),
                "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 1)
            ])
            if let existing = acc {
                acc = apply("CIAdditionCompositing", ci, [
                    kCIInputBackgroundImageKey: existing
                ])
            } else {
                acc = ci
            }
        }
        guard let result = acc else { return base }
        return render(result.cropped(to: extent), extent: extent) ?? base
    }

    static func maxBlend(_ a: UIImage, _ b: UIImage) -> UIImage {
        let base = normalized(a)
        guard let cgA = base.cgImage else { return base }
        let extent = CIImage(cgImage: cgA).extent
        let imgB = crop(normalized(b), aspect: extent.width / extent.height)
        guard let cgB = imgB.cgImage else { return base }
        let result = apply("CIMaximumCompositing", CIImage(cgImage: cgB), [
            kCIInputBackgroundImageKey: CIImage(cgImage: cgA)
        ])
        return render(result.cropped(to: extent), extent: extent) ?? base
    }

    static func doubleBlend(_ a: UIImage, _ b: UIImage) -> UIImage {
        let base = normalized(a)
        guard let cgA = base.cgImage else { return base }
        let extent = CIImage(cgImage: cgA).extent
        let imgB = crop(normalized(b), aspect: extent.width / extent.height)
        guard let cgB = imgB.cgImage else { return base }
        let result = apply("CIDissolveTransition", CIImage(cgImage: cgA), [
            kCIInputTargetImageKey: CIImage(cgImage: cgB),
            kCIInputTimeKey: 0.5
        ])
        return render(result.cropped(to: extent), extent: extent) ?? base
    }

    // MARK: 星芒

    static func addStarburst(_ image: UIImage, rays: Int) -> UIImage {
        guard rays > 0 else { return image }
        let base = normalized(image)
        let points = brightPoints(in: base, maxCount: 14)
        guard !points.isEmpty else { return base }
        let size = base.size
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            base.draw(in: CGRect(origin: .zero, size: size))
            let cg = ctx.cgContext
            let rayLength = min(size.width, size.height) * 0.16
            for point in points {
                let center = CGPoint(x: point.x * size.width, y: point.y * size.height)
                for i in 0..<rays {
                    let angle = CGFloat(i) * 2 * CGFloat.pi / CGFloat(rays) + CGFloat.pi / CGFloat(rays)
                    let end = CGPoint(x: center.x + cos(angle) * rayLength,
                                      y: center.y + sin(angle) * rayLength)
                    let colors = [UIColor.white.withAlphaComponent(0.95).cgColor,
                                  UIColor.white.withAlphaComponent(0).cgColor]
                    if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                                 colors: colors as CFArray,
                                                 locations: [0, 1]) {
                        cg.saveGState()
                        cg.setLineWidth(max(2, size.width * 0.0016))
                        cg.setLineCap(.round)
                        cg.move(to: center)
                        cg.addLine(to: end)
                        cg.replacePathWithStrokedPath()
                        cg.clip()
                        cg.drawLinearGradient(gradient, start: center, end: end, options: [])
                        cg.restoreGState()
                    }
                }
                // 中心光晕
                let glowR = rayLength * 0.22
                let colors = [UIColor.white.withAlphaComponent(0.85).cgColor,
                              UIColor.white.withAlphaComponent(0).cgColor]
                if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                             colors: colors as CFArray,
                                             locations: [0, 1]) {
                    cg.drawRadialGradient(gradient, startCenter: center, startRadius: 0,
                                          endCenter: center, endRadius: glowR, options: [])
                }
            }
        }
    }

    /// 在降采样图上找亮点，返回归一化坐标
    private static func brightPoints(in image: UIImage, maxCount: Int) -> [CGPoint] {
        let targetW = 160
        let scale = CGFloat(targetW) / max(image.size.width, 1)
        let targetH = max(1, Int(image.size.height * scale))
        guard let cg = image.cgImage else { return [] }
        var pixels = [UInt8](repeating: 0, count: targetW * targetH * 4)
        guard let ctx = CGContext(data: &pixels, width: targetW, height: targetH,
                                  bitsPerComponent: 8, bytesPerRow: targetW * 4,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return [] }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: targetW, height: targetH))
        var candidates: [(point: CGPoint, brightness: Double)] = []
        for y in 0..<targetH {
            for x in 0..<targetW {
                let i = (y * targetW + x) * 4
                let r = Double(pixels[i]) / 255
                let g = Double(pixels[i + 1]) / 255
                let b = Double(pixels[i + 2]) / 255
                let brightness = 0.299 * r + 0.587 * g + 0.114 * b
                if brightness > 0.93 {
                    // CGContext 原点在左下，y 需翻转回图像坐标
                    candidates.append((CGPoint(x: CGFloat(x) / CGFloat(targetW),
                                               y: 1 - CGFloat(y) / CGFloat(targetH)), brightness))
                }
            }
        }
        candidates.sort { $0.brightness > $1.brightness }
        var picked: [CGPoint] = []
        for candidate in candidates {
            if picked.allSatisfy({ hypot($0.x - candidate.point.x, $0.y - candidate.point.y) > 0.07 }) {
                picked.append(candidate.point)
                if picked.count >= maxCount { break }
            }
        }
        return picked
    }

    // MARK: 水印相框

    static func framed(_ image: UIImage,
                       style: FrameStyle,
                       deviceName: String,
                       params: String) -> UIImage {
        let base = normalized(image)
        let w = base.size.width
        let h = base.size.height
        let side: CGFloat
        let bottom: CGFloat
        let bg: UIColor
        switch style {
        case .classic: side = w * 0.045; bottom = h * 0.16 + 60; bg = .white
        case .logoOnly: side = w * 0.02; bottom = h * 0.09 + 30; bg = .white
        case .gallery: side = w * 0.09; bottom = h * 0.22 + 80; bg = UIColor(red: 0.97, green: 0.96, blue: 0.94, alpha: 1)
        case .noel: side = w * 0.05; bottom = h * 0.17 + 60; bg = UIColor(red: 0.99, green: 0.99, blue: 1.0, alpha: 1)
        }
        let top = side
        let canvas = CGSize(width: w + side * 2, height: h + top + bottom)
        let renderer = UIGraphicsImageRenderer(size: canvas)
        return renderer.image { ctx in
            bg.setFill()
            ctx.fill(CGRect(origin: .zero, size: canvas))
            base.draw(in: CGRect(x: side, y: top, width: w, height: h))

            let cg = ctx.cgContext
            if style == .noel {
                // 雪点装饰
                var seed: UInt64 = 42
                func rand() -> CGFloat {
                    seed = seed &* 6364136223846793005 &+ 1442695040888963407
                    return CGFloat((seed >> 33) % 10000) / 10000.0
                }
                UIColor(red: 0.75, green: 0.85, blue: 0.95, alpha: 0.9).setFill()
                for _ in 0..<90 {
                    let x = rand() * canvas.width
                    let y = rand() * canvas.height
                    if x > side, x < side + w, y > top, y < top + h { continue }
                    let r = 2 + rand() * 5
                    cg.fillEllipse(in: CGRect(x: x, y: y, width: r, height: r))
                }
            }

            let textY = top + h + bottom * 0.28
            // 红色 H 标
            let hFont = UIFont(name: "Georgia-BoldItalic", size: bottom * 0.34)
                ?? UIFont.systemFont(ofSize: bottom * 0.34, weight: .bold)
            let hText = NSAttributedString(string: "H", attributes: [
                .font: hFont,
                .foregroundColor: UIColor(red: 0.84, green: 0.13, blue: 0.15, alpha: 1)
            ])
            let hSize = hText.size()
            hText.draw(at: CGPoint(x: side, y: textY - hSize.height * 0.1))

            // HASSELBLAD 字标
            let brandFont = UIFont(name: "Georgia-Italic", size: bottom * 0.30)
                ?? UIFont.systemFont(ofSize: bottom * 0.30, weight: .semibold)
            let brand = NSAttributedString(string: "HASSELBLAD", attributes: [
                .font: brandFont,
                .foregroundColor: UIColor(white: 0.12, alpha: 1),
                .kern: bottom * 0.06
            ])
            brand.draw(at: CGPoint(x: side + hSize.width + bottom * 0.18, y: textY))

            if style != .logoOnly {
                let paramFont = UIFont.monospacedSystemFont(ofSize: bottom * 0.17, weight: .regular)
                let line = deviceName.isEmpty ? params : "\(deviceName)   \(params)"
                let paramText = NSAttributedString(string: line, attributes: [
                    .font: paramFont,
                    .foregroundColor: UIColor(white: 0.45, alpha: 1)
                ])
                let pSize = paramText.size()
                paramText.draw(at: CGPoint(x: canvas.width - side - pSize.width, y: textY + bottom * 0.06))
            }
        }
    }

    // MARK: 保存到相册

    static func saveToPhotos(_ image: UIImage, completion: ((Bool) -> Void)? = nil) {
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async { completion?(false) }
                return
            }
            PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.creationRequestForAsset(from: image)
            } completionHandler: { success, _ in
                DispatchQueue.main.async { completion?(success) }
            }
        }
    }

    static func saveVideoToPhotos(_ url: URL, completion: ((Bool) -> Void)? = nil) {
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async { completion?(false) }
                return
            }
            PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
            } completionHandler: { success, _ in
                DispatchQueue.main.async { completion?(success) }
            }
        }
    }

    /// 估算剩余可拍张数（按可用空间 / 4MB）
    static func estimatedRemaining() -> Int {
        let attrs = try? FileManager.default.attributesOfFileSystem(
            forPath: NSHomeDirectory())
        let free = (attrs?[.systemFreeSize] as? NSNumber)?.int64Value ?? 0
        let count = Int(free / (4 * 1024 * 1024))
        return min(max(count, 0), 9999)
    }
}
