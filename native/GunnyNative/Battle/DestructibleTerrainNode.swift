import UIKit
import SpriteKit
import CoreGraphics

final class DestructibleTerrainNode: SKNode {
    private(set) var worldWidth: Int = 1600
    private(set) var worldHeight: Int = 1000

    private let backSprite = SKSpriteNode()
    private let deadSprite = SKSpriteNode()
    private let foreSprite = SKSpriteNode()

    private var foreContext: CGContext?
    private var forePixels: UnsafeMutablePointer<UInt8>?
    private var foreBytesPerRow: Int = 0

    private var deadPixels: [UInt8]?
    private var deadWidth: Int = 0
    private var deadHeight: Int = 0
    private(set) var tileMask: TerrainTileMask?

    var onTerrainModified: (() -> Void)?

    func loadMap(mapId: Int, completion: @escaping () -> Void) {
        removeAllChildren()
        let meta = AssetManager.shared.maps[mapId]
        worldWidth = max(1000, meta?.foreW ?? 1600)
        worldHeight = max(700, meta?.foreH ?? 1000)

        backSprite.anchorPoint = .zero
        backSprite.position = .zero
        backSprite.zPosition = -20
        backSprite.size = CGSize(width: worldWidth, height: worldHeight)
        backSprite.color = UIColor(red: 0.08, green: 0.12, blue: 0.22, alpha: 1.0)
        addChild(backSprite)

        deadSprite.anchorPoint = .zero
        deadSprite.position = .zero
        deadSprite.zPosition = -10
        addChild(deadSprite)

        foreSprite.anchorPoint = .zero
        foreSprite.position = .zero
        foreSprite.zPosition = -5
        addChild(foreSprite)

        let group = DispatchGroup()

        if meta?.hasBack ?? true {
            group.enter()
            AssetManager.shared.loadImage(relativePath: "/resource/v1.1/image/map/\(mapId)/back.jpg") { [weak self] img in
                if let self = self, let cg = img?.cgImage {
                    self.backSprite.texture = SKTexture(cgImage: cg)
                    self.backSprite.size = CGSize(width: self.worldWidth, height: self.worldHeight)
                }
                group.leave()
            }
        }

        if meta?.hasDead ?? false {
            group.enter()
            AssetManager.shared.loadImage(relativePath: "/resource/v1.1/image/map/\(mapId)/dead.png") { [weak self] img in
                if let self = self, let cg = img?.cgImage {
                    self.setupDeadBitmap(cg)
                }
                group.leave()
            }
        } else {
            deadPixels = nil
        }

        if meta?.hasFore ?? true {
            group.enter()
            AssetManager.shared.loadImage(relativePath: "/resource/v1.1/image/map/\(mapId)/fore.png") { [weak self] img in
                if let self = self, let cg = img?.cgImage {
                    self.setupMutableForeContext(from: cg)
                }
                group.leave()
            }
        } else {
            foreContext = nil
            forePixels = nil
            tileMask = nil
        }

        group.notify(queue: .main) { [weak self] in
            self?.onTerrainModified?()
            completion()
        }
    }

    deinit {
        forePixels?.deallocate()
    }

    private func setupDeadBitmap(_ cg: CGImage) {
        let w = cg.width
        let h = cg.height
        deadWidth = w
        deadHeight = h
        if w > worldWidth { worldWidth = w }
        if h > worldHeight { worldHeight = h }

        var buf = [UInt8](repeating: 0, count: w * h * 4)
        let cs = CGColorSpaceCreateDeviceRGB()
        if let ctx = CGContext(
            data: &buf,
            width: w,
            height: h,
            bitsPerComponent: 8,
            bytesPerRow: w * 4,
            space: cs,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) {
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
            deadPixels = buf
        }
        let tex = SKTexture(cgImage: cg)
        deadSprite.texture = tex
        deadSprite.size = CGSize(width: w, height: h)
        backSprite.size = CGSize(width: worldWidth, height: worldHeight)
    }

    private func setupMutableForeContext(from cg: CGImage) {
        forePixels?.deallocate()
        let w = cg.width
        let h = cg.height
        worldWidth = max(worldWidth, w)
        worldHeight = max(worldHeight, h)
        foreBytesPerRow = w * 4

        let ptr = UnsafeMutablePointer<UInt8>.allocate(capacity: h * foreBytesPerRow)
        ptr.initialize(repeating: 0, count: h * foreBytesPerRow)
        forePixels = ptr

        let cs = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: ptr,
            width: w,
            height: h,
            bitsPerComponent: 8,
            bytesPerRow: foreBytesPerRow,
            space: cs,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return }

        ctx.clear(CGRect(x: 0, y: 0, width: w, height: h))
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        foreContext = ctx
        tileMask = TerrainTileMask(cgImage: cg)
        refreshForeTexture()
        backSprite.size = CGSize(width: worldWidth, height: worldHeight)
    }

    private func refreshForeTexture() {
        guard let ctx = foreContext, let cg = ctx.makeImage() else { return }
        let tex = SKTexture(cgImage: cg)
        tex.filteringMode = .linear
        foreSprite.texture = tex
        foreSprite.size = CGSize(width: ctx.width, height: ctx.height)
    }

    func currentForeUIImage() -> UIImage? {
        if let cg = foreContext?.makeImage() {
            return UIImage(cgImage: cg)
        }
        if let tex = deadSprite.texture {
            return UIImage(cgImage: tex.cgImage())
        }
        return nil
    }

    func toScenePoint(_ gunnyPt: CGPoint) -> CGPoint {
        CGPoint(x: gunnyPt.x, y: CGFloat(worldHeight) - gunnyPt.y)
    }

    func isSolid(gunnyX: Int, gunnyY: Int) -> Bool {
        guard gunnyX >= 0 && gunnyY >= 0 && gunnyX < worldWidth && gunnyY < worldHeight else {
            return false
        }
        if let ctx = foreContext, let ptr = forePixels, gunnyX < ctx.width && gunnyY < ctx.height {
            let alpha = ptr[gunnyY * foreBytesPerRow + gunnyX * 4 + 3]
            if alpha > 25 { return true }
        }
        if let dp = deadPixels, gunnyX < deadWidth && gunnyY < deadHeight {
            let alpha = dp[gunnyY * (deadWidth * 4) + gunnyX * 4 + 3]
            if alpha > 25 { return true }
        }
        return false
    }

    func findStepPosition(fromX: Int, fromY: Int, deltaX: Int) -> CGPoint? {
        let nx = fromX + deltaX
        guard nx >= 15 && nx < worldWidth - 15 else { return nil }
        // Climb up to 14 px slope
        for climb in -14...24 {
            let testY = fromY + climb
            if isSolid(gunnyX: nx, gunnyY: testY) && !isSolid(gunnyX: nx, gunnyY: testY - 3) {
                return CGPoint(x: nx, y: testY - 1)
            }
        }
        // Drop down if ground carved away
        for drop in 25...400 {
            let testY = fromY + drop
            if testY >= worldHeight - 2 { return nil }
            if isSolid(gunnyX: nx, gunnyY: testY) {
                return CGPoint(x: nx, y: testY - 1)
            }
        }
        return CGPoint(x: nx, y: fromY)
    }

    func terrainTiltDegrees(at gunnyPt: CGPoint) -> CGFloat {
        let x0 = Int(gunnyPt.x) - 10
        let x1 = Int(gunnyPt.x) + 10
        let base = Int(gunnyPt.y)
        var yLeft = base
        var yRight = base
        for dy in -20...25 {
            if isSolid(gunnyX: x0, gunnyY: base + dy) { yLeft = base + dy; break }
        }
        for dy in -20...25 {
            if isSolid(gunnyX: x1, gunnyY: base + dy) { yRight = base + dy; break }
        }
        let rad = atan2(CGFloat(yRight - yLeft), 20.0)
        return max(-38, min(38, rad * 180.0 / .pi))
    }

    func digCrater(gunnyX: CGFloat, gunnyY: CGFloat, craterId: Int, fallbackRadius: CGFloat) {
        guard let ctx = foreContext else { return }
        let qY = CGFloat(ctx.height) - gunnyY

        let applyMask: (UIImage?, UIImage?) -> Void = { [weak self] craterImg, brinkImg in
            guard let self = self, let ctx = self.foreContext else { return }
            ctx.saveGState()
            if let cgMask = craterImg?.cgImage {
                let w = CGFloat(cgMask.width)
                let h = CGFloat(cgMask.height)
                let rect = CGRect(x: gunnyX - w * 0.5, y: qY - h * 0.5, width: w, height: h)
                if let brinkCG = brinkImg?.cgImage {
                    ctx.setBlendMode(.sourceAtop)
                    let bw = CGFloat(brinkCG.width)
                    let bh = CGFloat(brinkCG.height)
                    ctx.draw(brinkCG, in: CGRect(x: gunnyX - bw * 0.5, y: qY - bh * 0.5, width: bw, height: bh))
                }
                ctx.setBlendMode(.destinationOut)
                ctx.draw(cgMask, in: rect)
            } else {
                let r = max(24, fallbackRadius)
                ctx.setBlendMode(.sourceAtop)
                ctx.setStrokeColor(UIColor(red: 0.18, green: 0.10, blue: 0.05, alpha: 0.85).cgColor)
                ctx.setLineWidth(6)
                ctx.strokeEllipse(in: CGRect(x: gunnyX - r - 2, y: qY - r - 2, width: (r + 2) * 2, height: (r + 2) * 2))

                ctx.setBlendMode(.destinationOut)
                ctx.setFillColor(UIColor.black.cgColor)
                ctx.fillEllipse(in: CGRect(x: gunnyX - r, y: qY - r, width: r * 2, height: r * 2))
            }
            ctx.restoreGState()
            self.tileMask?.dig(
                cx: Int(gunnyX.rounded()),
                cy: Int(gunnyY.rounded()),
                craterImage: craterImg,
                fallbackRadius: Int(fallbackRadius.rounded())
            )
            self.refreshForeTexture()
            if Thread.isMainThread {
                self.onTerrainModified?()
            } else {
                DispatchQueue.main.async { [weak self] in
                    self?.onTerrainModified?()
                }
            }
        }

        if PakArchive.shared.isLoaded {
            let bitmaps = AssetManager.shared.craterBitmaps(craterId: craterId)
            applyMask(bitmaps.crater, bitmaps.brink)
            return
        }

        if craterId > 0 {
            let cPath = "/resource/v1.1/image/bomb/crater/\(craterId)/crater.png"
            let bPath = "/resource/v1.1/image/bomb/crater/\(craterId)/craterBrink.png"
            AssetManager.shared.loadImage(relativePath: cPath) { cImg in
                if cImg != nil {
                    AssetManager.shared.loadImage(relativePath: bPath) { bImg in
                        applyMask(cImg, bImg)
                    }
                } else {
                    applyMask(nil, nil)
                }
            }
        } else {
            applyMask(nil, nil)
        }
    }
}
