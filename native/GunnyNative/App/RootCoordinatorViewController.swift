import UIKit

final class RootCoordinatorViewController: UIViewController {
    private var activeChild: UIViewController?
    private let toastLabel = UILabel()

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

        switchToRoute(GameSession.shared.route)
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
        view.addSubview(toastLabel)

        NSLayoutConstraint.activate([
            toastLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            toastLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            toastLabel.widthAnchor.constraint(lessThanOrEqualTo: view.widthAnchor, multiplier: 0.75),
            toastLabel.heightAnchor.constraint(greaterThanOrEqualToConstant: 34)
        ])
    }

    private func switchToRoute(_ route: AppScreenRoute) {
        if presentedViewController != nil {
            dismiss(animated: false)
        }

        let nextVC: UIViewController
        switch route {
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
                if let toast = self?.toastLabel {
                    self?.view.bringSubviewToFront(toast)
                }
            }
        } else {
            addChild(nextVC)
            nextVC.view.frame = view.bounds
            nextVC.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            view.insertSubview(nextVC.view, belowSubview: toastLabel)
            nextVC.didMove(toParent: self)
        }
        activeChild = nextVC
    }

    private func showToast(_ text: String) {
        toastLabel.text = "  \(text)  "
        view.bringSubviewToFront(toastLabel)
        UIView.animate(withDuration: 0.18) {
            self.toastLabel.alpha = 1.0
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) { [weak self] in
            UIView.animate(withDuration: 0.3) {
                self?.toastLabel.alpha = 0
            }
        }
    }
}
