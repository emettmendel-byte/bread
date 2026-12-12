import SwiftUI

struct BookCover: View {
    let coverID: Int?
    var width: CGFloat = 44

    var body: some View {
        AsyncImage(url: coverID.map { OpenLibrary.coverURL(id: $0) }) { phase in
            if let image = phase.image {
                image.resizable().scaledToFill()
            } else {
                placeholder
            }
        }
        .frame(width: width, height: width * 1.5)
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .accessibilityHidden(true)
    }

    private var placeholder: some View {
        Rectangle()
            .fill(.quaternary)
            .overlay {
                Image(systemName: "book.closed")
                    .foregroundStyle(.secondary)
            }
    }
}

struct BookRowContent: View {
    let title: String
    let authorLine: String
    let coverID: Int?
    var detail: String?

    var body: some View {
        HStack(spacing: 12) {
            BookCover(coverID: coverID)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                    .lineLimit(2)
                Text(authorLine)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                if let detail {
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .padding(.vertical, 2)
    }
}
