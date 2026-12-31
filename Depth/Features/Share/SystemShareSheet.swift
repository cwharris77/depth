import LinkPresentation
import SwiftUI
import UIKit

/// The system share sheet presented through UIKit, which unlike `ShareLink` reports
/// whether the reader finished sharing.
@MainActor
enum SystemShareSheet {
    static func present(
        title: String, image: UIImage?, preview: UIImage?, onCompleted: @escaping () -> Void
    ) {
        let window = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .filter { $0.activationState == .foregroundActive }
            .compactMap(\.keyWindow)
            .first
        guard var presenter = window?.rootViewController else { return }
        while let presented = presenter.presentedViewController { presenter = presented }

        let items: [Any] =
            if let image {
                [ShareImageSource(image: image, preview: preview ?? image, title: title), title]
            } else {
                [title]
            }
        let sheet = UIActivityViewController(activityItems: items, applicationActivities: nil)
        sheet.completionWithItemsHandler = { _, completed, _, _ in
            if completed { onCompleted() }
        }
        // Regular widths show the sheet as a popover, which traps without an anchor.
        if let popover = sheet.popoverPresentationController {
            popover.sourceView = presenter.view
            popover.sourceRect = CGRect(
                x: presenter.view.bounds.midX, y: presenter.view.bounds.midY, width: 0, height: 0)
            popover.permittedArrowDirections = []
        }
        presenter.present(sheet, animated: true)
    }
}

/// Shares one image while showing a separately composed thumbnail in the sheet's header.
private final class ShareImageSource: NSObject, UIActivityItemSource {
    private let image: UIImage
    private let preview: UIImage
    private let title: String

    init(image: UIImage, preview: UIImage, title: String) {
        self.image = image
        self.preview = preview
        self.title = title
    }

    func activityViewControllerPlaceholderItem(_: UIActivityViewController) -> Any { image }

    func activityViewController(
        _: UIActivityViewController, itemForActivityType _: UIActivity.ActivityType?
    ) -> Any? { image }

    func activityViewController(
        _: UIActivityViewController, subjectForActivityType _: UIActivity.ActivityType?
    ) -> String { title }

    func activityViewControllerLinkMetadata(_: UIActivityViewController) -> LPLinkMetadata? {
        let metadata = LPLinkMetadata()
        metadata.title = title
        metadata.imageProvider = NSItemProvider(object: preview)
        return metadata
    }
}
