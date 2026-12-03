import AppKit

nonisolated enum ContentFill {
    enum Failure: LocalizedError {
        case noSource
        var errorDescription: String? { "周围可用于参考的像素不足，无法合成填充内容。请适当缩小选区并保留周围照片画面。" }
    }
    static func run(_ job: FilterJob) throws -> CGImage {
        guard let selection = job.selection else { throw Failure.noSource }
        let w=job.image.width, h=job.image.height
        let pixels = try BrushRaster.context(width: w, height: h, mask: false)
        let mask = try BrushRaster.context(width: w, height: h, mask: true)
        let rect = CGRect(x: 0, y: 0, width: w, height: h)
        BrushRaster.draw(job.image, in: rect, mask: false, context: pixels)
        mask.saveGState()
        mask.concatenate(job.mapping.inverted())
        selection.apply(to: mask)
        mask.setFillColor(gray: 1, alpha: 1)
        mask.fill(rect.applying(job.mapping))
        mask.restoreGState()
        // Multi-scale PatchMatch (PatchPixels.c), the same engine as Spot Healing's Content-Aware mode.
        let result = patch_fill(pixels.data!.assumingMemoryBound(to: UInt8.self), pixels.bytesPerRow,
            mask.data!.assumingMemoryBound(to: UInt8.self), mask.bytesPerRow, Int32(w), Int32(h), job.seed)
        guard result != 0 else { throw Failure.noSource }
        guard result == 1, let image = pixels.makeImage() else { throw ExportError.render }
        return image
    }
}
