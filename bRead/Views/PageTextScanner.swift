import SwiftUI
import VisionKit

/// Holds what the camera currently reads. Not observable on purpose: it changes many
/// times a second and is only needed when the reader takes the picture.
final class PageTextFeed {
    var lines: [PageNumber.Line] = []
}

/// Live camera view that recognizes printed text.
struct PageTextScanner: UIViewControllerRepresentable {
    let feed: PageTextFeed
    var isScanning: Bool
    /// The reader tapped a piece of recognized text.
    var onTap: ([PageNumber.Line]) -> Void
    var onUnavailable: () -> Void

    static var isSupported: Bool { DataScannerViewController.isSupported }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.text()],
            qualityLevel: .accurate,
            recognizesMultipleItems: true,
            isHighFrameRateTrackingEnabled: false,
            isHighlightingEnabled: true
        )
        scanner.delegate = context.coordinator
        return scanner
    }

    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {
        context.coordinator.parent = self
        if isScanning, !scanner.isScanning {
            do {
                try scanner.startScanning()
            } catch {
                // Changing state during a view update isn't allowed, so report it just after.
                Task { onUnavailable() }
            }
        } else if !isScanning, scanner.isScanning {
            scanner.stopScanning()
        }
    }

    static func dismantleUIViewController(_ scanner: DataScannerViewController, coordinator: Coordinator) {
        scanner.stopScanning()
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        var parent: PageTextScanner

        init(parent: PageTextScanner) {
            self.parent = parent
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            parent.feed.lines = lines(in: allItems, of: dataScanner)
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didUpdate updatedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            parent.feed.lines = lines(in: allItems, of: dataScanner)
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didRemove removedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            parent.feed.lines = lines(in: allItems, of: dataScanner)
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didTapOn item: RecognizedItem) {
            guard parent.isScanning else { return }
            parent.onTap(lines(in: [item], of: dataScanner))
        }

        func dataScanner(_ dataScanner: DataScannerViewController, becameUnavailableWithError error: DataScannerViewController.ScanningUnavailable) {
            parent.onUnavailable()
        }

        /// VisionKit groups nearby lines into one item, so split them and spread them over its height.
        private func lines(in items: [RecognizedItem], of scanner: DataScannerViewController) -> [PageNumber.Line] {
            let height = max(scanner.view.bounds.height, 1)
            return items.flatMap { item -> [PageNumber.Line] in
                guard case .text(let text) = item else { return [] }
                let parts = text.transcript.split(whereSeparator: \.isNewline)
                let top = min(item.bounds.topLeft.y, item.bounds.topRight.y)
                let bottom = max(item.bounds.bottomLeft.y, item.bounds.bottomRight.y)
                return parts.enumerated().map { index, part in
                    let middle = (Double(index) + 0.5) / Double(parts.count)
                    return PageNumber.Line(text: String(part), y: (top + (bottom - top) * middle) / height)
                }
            }
        }
    }
}
