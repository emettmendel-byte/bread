import SwiftUI

/// A labeled number field that only accepts page numbers.
struct PageField<Accessory: View>: View {
    let title: String
    @Binding var text: String
    var isFocused: FocusState<Bool>.Binding
    @ViewBuilder var accessory: Accessory

    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .body) private var fieldWidth = 72.0

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 8))
        layout {
            Text(title)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityHidden(true)
            HStack(spacing: 8) {
                TextField("Page", text: $text)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.center)
                    .fontWeight(.semibold)
                    .monospacedDigit()
                    .focused(isFocused)
                    .padding(.vertical, 8)
                    .frame(width: fieldWidth)
                    .background(Color(.tertiarySystemFill), in: .rect(cornerRadius: 10))
                    .accessibilityLabel(title)
                accessory
            }
        }
        .onChange(of: text) { _, new in
            let clean = PageNumber.sanitized(new)
            if clean != new { text = clean }
        }
    }
}

extension PageField where Accessory == EmptyView {
    init(title: String, text: Binding<String>, isFocused: FocusState<Bool>.Binding) {
        self.init(title: title, text: text, isFocused: isFocused) { EmptyView() }
    }
}

struct PageWarning: View {
    let warning: PageNumber.Warning

    var body: some View {
        Label(warning.message, systemImage: "exclamationmark.triangle")
            .font(.footnote)
            .foregroundStyle(.secondary)
            .symbolRenderingMode(.hierarchical)
    }
}
