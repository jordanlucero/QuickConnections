//
//  InputBar.swift
//  QuickConnections
//

import SwiftUI

/// A Messages-style input bar: a text field in a Liquid Glass capsule with a capsule-shaped action button inset on the trailing edge.
///
/// Callers supply the text field so they can attach their own focus, submit, and validation behavior. While `isBusy` is true, the action button becomes a Stop button.
struct InputBar<Field: View>: View {
    let actionTitle: LocalizedStringResource
    let actionSystemImage: String
    let canPerformAction: Bool
    let isBusy: Bool
    let action: () -> Void
    let stop: () -> Void
    @ViewBuilder let field: Field

    /// Measured so the field is at least as tall as the button, which scales with Dynamic Type.
    @State private var buttonHeight: CGFloat = 0

    var body: some View {
        // The field is never shorter than the button, so a single line sits centered beside it. As a multiline field grows, bottom alignment keeps the button pinned beside the last line.
        HStack(alignment: .bottom, spacing: 8) {
            field
                .textFieldStyle(.plain)
                .padding(.vertical, 4)
                .frame(minHeight: buttonHeight)

            Group {
                if isBusy {
                    ActionButton(title: "Stop", systemImage: "stop.fill", action: stop)
                } else {
                    ActionButton(title: actionTitle, systemImage: actionSystemImage, action: action)
                        .disabled(!canPerformAction)
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { buttonHeight = $0 }
        }
        .padding(.leading, 16)
        .padding(.trailing, 6)
        .padding(.vertical, 6)
        // The radius is clamped to half the height, so a single line renders as a capsule and a taller multiline field becomes a rounded rectangle.
        #if os(visionOS)
        .glassBackgroundEffect(in: .rect(cornerRadius: 24))
        #else
        .glassEffect(in: .rect(cornerRadius: 24))
        #endif
        .padding(.horizontal)
        .padding(.bottom, 8)
    }
}

/// The icon-only, capsule-shaped button at the trailing edge of an `InputBar`.
private struct ActionButton: View {
    let title: LocalizedStringResource
    let systemImage: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label {
                Text(title)
            } icon: {
                Image(systemName: systemImage)
                    .padding(.horizontal, 6)
            }
            .labelStyle(.iconOnly)
        }
        #if os(visionOS)
        .buttonStyle(.borderedProminent)
        #else
        .buttonStyle(.glassProminent)
        #endif
        .buttonBorderShape(.capsule)
    }
}

#Preview {
    @Previewable @State var text = ""

    VStack {
        Spacer()
        InputBar(
            actionTitle: "Send",
            actionSystemImage: "arrow.up",
            canPerformAction: !text.isEmpty,
            isBusy: false,
            action: {},
            stop: {}
        ) {
            TextField("Message", text: $text, axis: .vertical)
                .lineLimit(1...6)
        }
    }
}
