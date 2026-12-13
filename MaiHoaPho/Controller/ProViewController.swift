//
//  ProViewController.swift
//  MaiHoaPho
//
//  Paywall screen for "MaiHoaPho Pro" (one-time purchase).
//  Built in code, no storyboard scene needed.
//
//  Usage: ProViewController.present(from: someViewController)
//

import UIKit

class ProViewController: UIViewController {

    // MARK: - Presenting helper
    static func present(from presenter: UIViewController) {
        let nav = UINavigationController(rootViewController: ProViewController())
        nav.modalPresentationStyle = .formSheet
        presenter.present(nav, animated: true, completion: nil)
    }

    // MARK: - UI
    private let scrollView    = UIScrollView()
    private let stack         = UIStackView()
    private let statusLabel   = UILabel()
    private let buyButton     = UIButton(type: .system)
    private let restoreButton = UIButton(type: .system)
    private let spinner       = UIActivityIndicatorView(style: .medium)

    private var isBusy = false {
        didSet { updateUI() }
    }

    private let benefits: [(icon: String, text: String)] = [
        ("lock.open.fill", "Mở khóa toàn bộ \(GameTitleList.proPartCount) ván cờ Pro, gồm Quất Trung Bí"),
        ("arrow.down.circle.fill", "Nội dung Pro mới được tự động cập nhật vào ứng dụng"),
        ("checkmark.seal.fill", "Mua một lần, dùng mãi mãi - không phải gói thuê bao"),
        ("iphone", "Dùng trên mọi iPhone cùng Apple ID (bấm \"Khôi phục giao dịch\")"),
        ("heart.fill", "Ủng hộ việc bổ sung thêm sách cờ mới"),
    ]

    override func viewDidLoad() {
        super.viewDidLoad()

        title = "MaiHoaPho Pro"
        view.backgroundColor = .systemBackground
        navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem: .close,
                                                            target: self,
                                                            action: #selector(closeTapped))
        buildLayout()
        updateUI()

        NotificationCenter.default.addObserver(self,
                                               selector: #selector(proStatusChanged),
                                               name: .proStatusDidChange,
                                               object: nil)

        // Price may not be loaded yet (first launch / slow network)
        Task { @MainActor in
            if StoreManager.shared.proProduct == nil {
                await StoreManager.shared.loadProducts()
            }
            self.updateUI()
        }
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    // MARK: - Layout
    private func buildLayout() {
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        stack.axis      = .vertical
        stack.spacing   = 16
        stack.alignment = .fill
        stack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(stack)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            stack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 24),
            stack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -24),
            stack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -24),
        ])

        // Header icon
        let headerIcon = UIImageView(image: UIImage(systemName: "crown.fill"))
        headerIcon.tintColor   = .systemOrange
        headerIcon.contentMode = .scaleAspectFit
        headerIcon.heightAnchor.constraint(equalToConstant: 64).isActive = true
        stack.addArrangedSubview(headerIcon)

        // Title + subtitle
        let titleLabel = UILabel()
        titleLabel.text          = "Nâng cấp MaiHoaPho Pro"
        titleLabel.font          = .preferredFont(forTextStyle: .title1)
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 0
        stack.addArrangedSubview(titleLabel)

        let subtitle = UILabel()
        subtitle.text          = "Bản miễn phí có Mai Hoa Phổ, Những nước cờ hay và phần xem thử của mỗi sách Pro."
        subtitle.font          = .preferredFont(forTextStyle: .subheadline)
        subtitle.textColor     = .secondaryLabel
        subtitle.textAlignment = .center
        subtitle.numberOfLines = 0
        stack.addArrangedSubview(subtitle)
        stack.setCustomSpacing(24, after: subtitle)

        // Benefits
        for benefit in benefits {
            stack.addArrangedSubview(benefitRow(icon: benefit.icon, text: benefit.text))
        }

        // Status (price / already Pro)
        statusLabel.font          = .preferredFont(forTextStyle: .footnote)
        statusLabel.textColor     = .secondaryLabel
        statusLabel.textAlignment = .center
        statusLabel.numberOfLines = 0
        stack.setCustomSpacing(32, after: stack.arrangedSubviews.last!)
        stack.addArrangedSubview(statusLabel)

        // Buy button
        buyButton.titleLabel?.font = .preferredFont(forTextStyle: .headline)
        buyButton.backgroundColor  = .systemOrange
        buyButton.setTitleColor(.white, for: .normal)
        buyButton.setTitleColor(UIColor.white.withAlphaComponent(0.6), for: .disabled)
        buyButton.layer.cornerRadius = 12
        buyButton.heightAnchor.constraint(equalToConstant: 52).isActive = true
        buyButton.addTarget(self, action: #selector(buyTapped), for: .touchUpInside)
        stack.addArrangedSubview(buyButton)

        // Restore button
        restoreButton.setTitle("Khôi phục giao dịch", for: .normal)
        restoreButton.addTarget(self, action: #selector(restoreTapped), for: .touchUpInside)
        stack.addArrangedSubview(restoreButton)

        spinner.hidesWhenStopped = true
        stack.addArrangedSubview(spinner)
    }

    private func benefitRow(icon: String, text: String) -> UIView {
        let imageView = UIImageView(image: UIImage(systemName: icon))
        imageView.tintColor   = .systemOrange
        imageView.contentMode = .scaleAspectFit
        imageView.widthAnchor.constraint(equalToConstant: 28).isActive = true

        let label = UILabel()
        label.text          = text
        label.font          = .preferredFont(forTextStyle: .body)
        label.numberOfLines = 0

        let row = UIStackView(arrangedSubviews: [imageView, label])
        row.axis      = .horizontal
        row.spacing   = 12
        row.alignment = .center
        return row
    }

    // MARK: - State
    private func updateUI() {
        let isPro = StoreManager.isPro

        if isPro {
            statusLabel.text = "Bạn đã là thành viên Pro. Cảm ơn bạn đã ủng hộ!"
            buyButton.setTitle("Đã kích hoạt Pro", for: .normal)
            buyButton.isEnabled = false
            buyButton.backgroundColor = .systemGreen
        }
        else if let product = StoreManager.shared.proProduct {
            statusLabel.text = "Thanh toán một lần qua Apple ID."
            buyButton.setTitle("Mua Pro - \(product.displayPrice)", for: .normal)
            buyButton.isEnabled = !isBusy
            buyButton.backgroundColor = .systemOrange
        }
        else {
            statusLabel.text = "Đang tải giá..."
            buyButton.setTitle("Mua Pro", for: .normal)
            buyButton.isEnabled = false
            buyButton.backgroundColor = .systemOrange
        }

        restoreButton.isEnabled = !isBusy && !isPro
        isBusy ? spinner.startAnimating() : spinner.stopAnimating()
    }

    // MARK: - Actions
    @objc private func closeTapped() {
        dismiss(animated: true, completion: nil)
    }

    @objc private func proStatusChanged() {
        updateUI()
    }

    @objc private func buyTapped() {
        guard !isBusy else { return }
        isBusy = true

        Task { @MainActor in
            defer { self.isBusy = false }
            do {
                let outcome = try await StoreManager.shared.purchasePro()
                switch outcome {
                case .success:
                    self.showAlert(title: "Cảm ơn bạn!",
                                   message: "Đã mở khóa MaiHoaPho Pro.",
                                   closeAfter: true)
                case .pending:
                    self.showAlert(title: "Đang chờ duyệt",
                                   message: "Giao dịch đang chờ xác nhận (ví dụ: chờ phụ huynh duyệt). Pro sẽ tự kích hoạt khi giao dịch hoàn tất.")
                case .cancelled:
                    break
                }
            } catch {
                self.showAlert(title: "Không mua được", message: error.localizedDescription)
            }
        }
    }

    @objc private func restoreTapped() {
        guard !isBusy else { return }
        isBusy = true

        Task { @MainActor in
            defer { self.isBusy = false }
            do {
                try await StoreManager.shared.restore()
                if StoreManager.isPro {
                    self.showAlert(title: "Đã khôi phục",
                                   message: "MaiHoaPho Pro đã được kích hoạt lại.",
                                   closeAfter: true)
                } else {
                    self.showAlert(title: "Không tìm thấy giao dịch",
                                   message: "Apple ID này chưa mua MaiHoaPho Pro.")
                }
            } catch {
                self.showAlert(title: "Không khôi phục được", message: error.localizedDescription)
            }
        }
    }

    private func showAlert(title: String, message: String, closeAfter: Bool = false) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in
            if closeAfter {
                self.dismiss(animated: true, completion: nil)
            }
        })
        present(alert, animated: true, completion: nil)
    }
}
