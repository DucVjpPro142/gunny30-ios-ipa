import UIKit

final class RootCoordinatorViewController: UIViewController {
    private var activeChild: UIViewController?
    private let toastLabel = UILabel()
    private var toastConstraints: [NSLayoutConstraint] = []
    private var toastHideWorkItem: DispatchWorkItem?

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        .landscape
    }

    override var prefersStatusBarHidden: Bool {
        true
    }

    override var prefersHomeIndicatorAutoHidden: Bool {
        true
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = GunnyTheme.bgDeep
        setupToastBanner()

        GameSession.shared.onRouteChanged = { [weak self] route in
            self?.switchToRoute(route)
        }
        GameSession.shared.onToastMessage = { [weak self] msg in
            self?.showToast(msg)
        }

        GameSession.shared.bootOfflineMode()
        if activeChild == nil {
            switchToRoute(GameSession.shared.route)
        }
    }

    private func setupToastBanner() {
        toastLabel.translatesAutoresizingMaskIntoConstraints = false
        toastLabel.backgroundColor = UIColor(red: 0.12, green: 0.16, blue: 0.26, alpha: 0.95)
        toastLabel.textColor = GunnyTheme.gold
        toastLabel.font = .systemFont(ofSize: 13, weight: .bold)
        toastLabel.textAlignment = .center
        toastLabel.layer.cornerRadius = 12
        toastLabel.layer.borderWidth = 1.2
        toastLabel.layer.borderColor = GunnyTheme.gold.withAlphaComponent(0.6).cgColor
        toastLabel.clipsToBounds = true
        toastLabel.alpha = 0
        attachToast(to: view)
    }

    private func attachToast(to host: UIView) {
        guard toastLabel.superview !== host else { return }
        NSLayoutConstraint.deactivate(toastConstraints)
        toastConstraints.removeAll()
        toastLabel.removeFromSuperview()
        host.addSubview(toastLabel)

        toastConstraints = [
            toastLabel.centerXAnchor.constraint(equalTo: host.centerXAnchor),
            toastLabel.topAnchor.constraint(equalTo: host.safeAreaLayoutGuide.topAnchor, constant: 8),
            toastLabel.widthAnchor.constraint(lessThanOrEqualTo: host.widthAnchor, multiplier: 0.75),
            toastLabel.heightAnchor.constraint(greaterThanOrEqualToConstant: 34)
        ]
        NSLayoutConstraint.activate(toastConstraints)
    }

    private func switchToRoute(_ route: AppScreenRoute) {
        if presentedViewController != nil {
            dismiss(animated: false)
        }

        let nextVC: UIViewController
        switch route {
        case .createCharacter: nextVC = CharacterCreationViewController()
        case .launcher: nextVC = LauncherViewController()
        case .hall: nextVC = HallViewController()
        case .room: nextVC = RoomViewController()
        case .battle: nextVC = BattleViewController()
        }

        if let old = activeChild {
            old.willMove(toParent: nil)
            addChild(nextVC)
            nextVC.view.frame = view.bounds
            nextVC.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            transition(
                from: old,
                to: nextVC,
                duration: 0.22,
                options: [.transitionCrossDissolve],
                animations: nil
            ) { [weak self] _ in
                old.removeFromParent()
                nextVC.didMove(toParent: self)
                if let toast = self?.toastLabel, let host = toast.superview {
                    host.bringSubviewToFront(toast)
                }
            }
        } else {
            addChild(nextVC)
            nextVC.view.frame = view.bounds
            nextVC.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            if toastLabel.superview === view {
                view.insertSubview(nextVC.view, belowSubview: toastLabel)
            } else {
                view.addSubview(nextVC.view)
            }
            nextVC.didMove(toParent: self)
        }
        activeChild = nextVC
    }

    private func showToast(_ text: String) {
        let host: UIView = view.window ?? view
        attachToast(to: host)
        toastLabel.text = "  \(text)  "
        host.bringSubviewToFront(toastLabel)

        toastHideWorkItem?.cancel()
        toastLabel.layer.removeAllAnimations()
        UIView.animate(withDuration: 0.18) {
            self.toastLabel.alpha = 1.0
        }
        let work = DispatchWorkItem { [weak self] in
            UIView.animate(withDuration: 0.3) {
                self?.toastLabel.alpha = 0
            }
        }
        toastHideWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.8, execute: work)
    }
}
