import UIKit

/// Over the wall while it loads, and when it couldn't.
final class CoverView: UIView {
    private let spinner = UIActivityIndicatorView(style: .large)
    private let title = UILabel()
    private let body = UILabel()
    private let problem = UIStackView()
    private let closeButton = UIButton(type: .system)

    init(retry: @escaping () -> Void, close: @escaping () -> Void) {
        super.init(frame: .zero)
        // Takes taps meant for nothing, rather than letting them through to the wall underneath.
        isUserInteractionEnabled = true
        backgroundColor = Theme.background

        spinner.color = Theme.muted
        spinner.accessibilityLabel = Theme.loading
        spinner.hidesWhenStopped = true

        title.font = .preferredFont(forTextStyle: .title3)
        title.textColor = Theme.text
        body.font = .preferredFont(forTextStyle: .subheadline)
        body.textColor = Theme.muted
        for label in [title, body] {
            label.adjustsFontForContentSizeCategory = true
            label.numberOfLines = 0
            label.textAlignment = .center
        }

        var look = UIButton.Configuration.filled()
        look.baseBackgroundColor = Theme.accent
        look.baseForegroundColor = .white
        look.title = Theme.retry
        look.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 20, bottom: 10, trailing: 20)
        let retryButton = UIButton(configuration: look, primaryAction: UIAction { _ in retry() })

        problem.axis = .vertical
        problem.alignment = .center
        problem.spacing = 8
        problem.addArrangedSubview(title)
        problem.addArrangedSubview(body)
        problem.setCustomSpacing(20, after: body)
        problem.addArrangedSubview(retryButton)
        problem.isHidden = true

        closeButton.setImage(UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 17, weight: .semibold)), for: .normal)
        closeButton.tintColor = Theme.text
        closeButton.accessibilityLabel = Theme.close
        closeButton.addAction(UIAction { _ in close() }, for: .primaryActionTriggered)

        for view in [spinner, problem, closeButton] as [UIView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        NSLayoutConstraint.activate([
            spinner.centerXAnchor.constraint(equalTo: centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: centerYAnchor),
            problem.centerYAnchor.constraint(equalTo: centerYAnchor),
            problem.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 32),
            problem.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -32),
            closeButton.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            closeButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            closeButton.widthAnchor.constraint(equalToConstant: 44),
            closeButton.heightAnchor.constraint(equalToConstant: 44),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Not in a storyboard.") }

    func loading() {
        layer.removeAllAnimations()
        alpha = 1
        isHidden = false
        problem.isHidden = true
        spinner.startAnimating()
    }

    func problem(title titleText: String, body bodyText: String) {
        loading()
        spinner.stopAnimating()
        title.text = titleText
        body.text = bodyText
        problem.isHidden = false
        UIAccessibility.post(notification: .screenChanged, argument: title)
    }

    func reveal() {
        UIView.animate(withDuration: 0.18, animations: { self.alpha = 0 }, completion: { done in
            if done { self.isHidden = true }
            self.spinner.stopAnimating()
        })
    }
}
