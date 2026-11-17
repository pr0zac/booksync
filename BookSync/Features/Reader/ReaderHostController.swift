import ReadiumNavigator
import SwiftUI

struct IndependentNavigator: UIViewControllerRepresentable {
    let navigator: EPUBNavigatorViewController
    let model: IndependentUseModel
    func makeUIViewController(context: Context) -> ReaderHostController {
        ReaderHostController(navigator: navigator, model: model)
    }
    func updateUIViewController(_ controller: ReaderHostController, context: Context) {}
}

final class ReaderHostController: UIViewController {
    static let continueAction = EditingAction(title: "Continue from this sentence", action: #selector(continueFromSelection(_:)))
    private let navigator: EPUBNavigatorViewController
    private weak var model: IndependentUseModel?

    init(navigator: EPUBNavigatorViewController, model: IndependentUseModel) {
        self.navigator = navigator; self.model = model
        super.init(nibName: nil, bundle: nil)
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        addChild(navigator)
        navigator.view.frame = view.bounds
        navigator.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(navigator.view)
        navigator.didMove(toParent: self)
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (host: ReaderHostController, _: UITraitCollection) in
            guard let model = host.model, model.readerPreferences.theme == .system else { return }
            Task { await model.refreshReaderLayout() }
        }
    }

    override func viewWillTransition(to size: CGSize, with coordinator: any UIViewControllerTransitionCoordinator) {
        super.viewWillTransition(to: size, with: coordinator)
        coordinator.animate(alongsideTransition: nil) { [weak self] _ in
            Task { await self?.model?.refreshReaderLayout() }
        }
    }

    @objc func continueFromSelection(_ sender: Any?) {
        model?.continueFromSelection()
    }
}
