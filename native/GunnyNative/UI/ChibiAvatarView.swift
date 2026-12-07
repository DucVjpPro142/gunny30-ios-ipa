import UIKit

final class ChibiAvatarView: UIView {
    private let wingLeftView = UIImageView()
    private let wingRightView = UIImageView()
    private let clothView = UIImageView()
    private let faceView = UIImageView()
    private let hairView = UIImageView()
    private let headView = UIImageView()
    private let suitsView = UIImageView()
    private let glassView = UIImageView()
    private let effView = UIImageView()
    private let armView = UIImageView()

    private var faceBlinkFrames: [UIImage] = []
    private var blinkTimer: Timer?
    private var lastSignature: String = ""

    override init(frame: CGRect) {
        super.init(frame: frame)
        translatesAutoresizingMaskIntoConstraints = false
        setupLayers()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        blinkTimer?.invalidate()
    }

    private func setupLayers() {
        for wv in [wingLeftView, wingRightView] {
            wv.translatesAutoresizingMaskIntoConstraints = false
            wv.contentMode = .scaleAspectFit
            addSubview(wv)
        }
        wingRightView.transform = CGAffineTransform(scaleX: -1, y: 1)

        for iv in [clothView, faceView, hairView, headView, suitsView, glassView, effView, armView] {
            iv.translatesAutoresizingMaskIntoConstraints = false
            iv.contentMode = .scaleAspectFit
            addSubview(iv)
            NSLayoutConstraint.activate([
                iv.centerXAnchor.constraint(equalTo: centerXAnchor),
                iv.centerYAnchor.constraint(equalTo: centerYAnchor),
                iv.widthAnchor.constraint(equalTo: widthAnchor),
                iv.heightAnchor.constraint(equalTo: heightAnchor)
            ])
        }
        suitsView.isHidden = true
        glassView.isHidden = true
        effView.isHidden = true

        NSLayoutConstraint.activate([
            wingLeftView.trailingAnchor.constraint(equalTo: centerXAnchor, constant: 8),
            wingLeftView.centerYAnchor.constraint(equalTo: centerYAnchor, constant: 6),
            wingLeftView.widthAnchor.constraint(equalTo: widthAnchor, multiplier: 0.55),
            wingLeftView.heightAnchor.constraint(equalTo: heightAnchor, multiplier: 0.55),

            wingRightView.leadingAnchor.constraint(equalTo: centerXAnchor, constant: -8),
            wingRightView.centerYAnchor.constraint(equalTo: centerYAnchor, constant: 6),
            wingRightView.widthAnchor.constraint(equalTo: widthAnchor, multiplier: 0.55),
            wingRightView.heightAnchor.constraint(equalTo: heightAnchor, multiplier: 0.55)
        ])

        blinkTimer = Timer.scheduledTimer(withTimeInterval: 2.8, repeats: true) { [weak self] _ in
            self?.triggerBlink()
        }
    }

    func configure(with profile: PlayerProfile) {
        let sig = "\(profile.sex)|\(profile.style)|\(profile.weaponId)"
        guard sig != lastSignature else { return }
        lastSignature = sig

        let p = AssetManager.parseStyleParts(profile.style, sex: profile.sex)
        let s = p.sexFolder
        let hasHat = !p.head.isEmpty && p.head != "default"
        let suitPic = AssetManager.parseSuitsPic(profile.style)

        if !suitPic.isEmpty && suitPic != "default" {
            AssetManager.shared.loadImage(
                relativePath: "/resource/v1.1/image/equip/\(s)/suits/\(suitPic)/1/show.png"
            ) { [weak self] img in
                guard let self = self, self.lastSignature == sig else { return }
                if let img = img {
                    self.suitsView.image = img
                    self.suitsView.isHidden = false
                    self.clothView.isHidden = true
                    self.faceView.isHidden = true
                    self.hairView.isHidden = true
                    self.headView.isHidden = true
                } else {
                    self.suitsView.image = nil
                    self.suitsView.isHidden = true
                    self.loadBaseParts(parts: p, sexFolder: s, hasHat: hasHat, signature: sig)
                }
            }
        } else {
            suitsView.image = nil
            suitsView.isHidden = true
            loadBaseParts(parts: p, sexFolder: s, hasHat: hasHat, signature: sig)
        }

        if !p.glass.isEmpty && p.glass != "default" {
            AssetManager.shared.loadImage(relativePath: "/resource/v1.1/image/equip/\(s)/glass/\(p.glass)/1/show.png") { [weak self] img in
                guard let self = self, self.lastSignature == sig else { return }
                self.glassView.image = img
                self.glassView.isHidden = (img == nil)
            }
        } else {
            glassView.image = nil
            glassView.isHidden = true
        }

        if !p.eff.isEmpty && p.eff != "default" {
            AssetManager.shared.loadImage(relativePath: "/resource/v1.1/image/equip/\(s)/eff/\(p.eff)/1/show.png") { [weak self] img in
                guard let self = self, self.lastSignature == sig else { return }
                self.effView.image = img
                self.effView.isHidden = (img == nil)
            }
        } else {
            effView.image = nil
            effView.isHidden = true
        }

        var armPic = p.arm
        if (armPic.isEmpty || armPic == "default"), let tpl = AssetManager.shared.items[profile.weaponId], !tpl.pic.isEmpty {
            armPic = tpl.pic
        }
        AssetManager.shared.loadImage(
            relativePath: "/resource/v1.1/image/arm/\(armPic)/1/0/show.png",
            fallbackPath: "/resource/v1.1/image/arm/axe/1/0/show.png"
        ) { [weak self] img in
            guard let self = self, self.lastSignature == sig else { return }
            self.armView.image = img
        }

        if !p.wing.isEmpty {
            AssetManager.shared.loadImage(relativePath: "/resource/v1.1/image/equip/wing/\(p.wing)/icon.png") { [weak self] img in
                guard let self = self, self.lastSignature == sig else { return }
                self.wingLeftView.image = img
                self.wingRightView.image = img
                self.wingLeftView.isHidden = (img == nil)
                self.wingRightView.isHidden = (img == nil)
            }
        } else {
            wingLeftView.image = nil
            wingRightView.image = nil
            wingLeftView.isHidden = true
            wingRightView.isHidden = true
        }
    }

    private func loadBaseParts(
        parts p: (sexFolder: String, head: String, glass: String, hair: String, eff: String, cloth: String, face: String, arm: String, wing: String),
        sexFolder s: String,
        hasHat: Bool,
        signature sig: String
    ) {
        clothView.isHidden = false
        faceView.isHidden = false
        hairView.isHidden = false

        let hairSub = hasHat ? "a" : "b"

        AssetManager.shared.loadImage(
            relativePath: "/resource/v1.1/image/equip/\(s)/cloth/\(p.cloth)/1/show.png",
            fallbackPath: "/resource/v1.1/image/equip/\(s)/cloth/default/1/show.png"
        ) { [weak self] img in
            guard let self = self, self.lastSignature == sig else { return }
            self.clothView.image = img
        }

        AssetManager.shared.loadImage(
            relativePath: "/resource/v1.1/image/equip/\(s)/face/\(p.face)/1/show.png",
            fallbackPath: "/resource/v1.1/image/equip/\(s)/face/default/1/show.png"
        ) { [weak self] img in
            guard let self = self, self.lastSignature == sig, let img = img, let cg = img.cgImage else { return }
            // face show.png is 1000x312 (4 frames of 250x312)
            if cg.width >= cg.height * 2 {
                let fw = cg.width / 4
                var frames: [UIImage] = []
                for i in 0..<4 {
                    if let sub = cg.cropping(to: CGRect(x: i * fw, y: 0, width: fw, height: cg.height)) {
                        frames.append(UIImage(cgImage: sub))
                    }
                }
                self.faceBlinkFrames = frames
                self.faceView.image = frames.first
            } else {
                self.faceBlinkFrames = [img]
                self.faceView.image = img
            }
        }

        AssetManager.shared.loadImage(
            relativePath: "/resource/v1.1/image/equip/\(s)/hair/\(p.hair)/1/\(hairSub)/show.png",
            fallbackPath: "/resource/v1.1/image/equip/\(s)/hair/default/1/\(hairSub)/show.png"
        ) { [weak self] img in
            guard let self = self, self.lastSignature == sig else { return }
            self.hairView.image = img
        }

        if hasHat {
            AssetManager.shared.loadImage(relativePath: "/resource/v1.1/image/equip/\(s)/head/\(p.head)/1/show.png") { [weak self] img in
                guard let self = self, self.lastSignature == sig else { return }
                self.headView.image = img
                self.headView.isHidden = (img == nil || !self.suitsView.isHidden)
            }
        } else {
            headView.image = nil
            headView.isHidden = true
        }
    }

    private func triggerBlink() {
        guard !faceView.isHidden, faceBlinkFrames.count >= 3 else { return }
        faceView.image = faceBlinkFrames[2]
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) { [weak self] in
            guard let self = self, !self.faceView.isHidden else { return }
            self.faceView.image = self.faceBlinkFrames.first
        }
    }
}
