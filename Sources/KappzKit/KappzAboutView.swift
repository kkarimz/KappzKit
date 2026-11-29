import SwiftUI
import StoreKit

public struct KappzAboutView: View {
    public let config: KappzConfiguration
    private let subtitle: String?
    private let appIcon: Image?
    private let accent: Color
    private let onAccent: Color
    private let background: Color?

    public init(
        config: KappzConfiguration = KappzConfiguration(),
        subtitle: String? = nil,
        appIcon: Image? = nil,
        accent: Color = .accentColor,
        onAccent: Color = .white,
        background: Color? = nil
    ) {
        self.config = config
        self.subtitle = subtitle
        self.appIcon = appIcon
        self.accent = accent
        self.onAccent = onAccent
        self.background = background
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.requestReview) private var requestReview
    @State private var tipPrice: String?
    @State private var purchasing = false
    @State private var tipResult: TipResult?

    private struct TipResult: Identifiable {
        let id = UUID()
        let title: String
        let message: String
    }

    public var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 22) {
                    VStack(spacing: 8) {
                        if let appIcon {
                            appIcon
                                .resizable()
                                .scaledToFit()
                                .frame(width: 76, height: 76)
                                .clipShape(RoundedRectangle(cornerRadius: 18))
                                .accessibilityHidden(true)
                        } else {
                            Image(systemName: "app.badge.fill")
                                .font(.system(size: 56))
                                .foregroundStyle(accent)
                                .frame(width: 76, height: 76)
                                .accessibilityHidden(true)
                        }
                        Text(config.appName)
                            .font(.title.bold())
                        if let subtitle {
                            Text(subtitle)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        Text("Version \(config.formattedVersion)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if let productID = config.tipProductID, !productID.isEmpty {
                        coffeeButton(productID: productID)
                    }
                    VStack(spacing: 12) {
                        if let count = config.recordsCount, let title = config.recordsTitle {
                            HStack {
                                Label(title, systemImage: "list.number")
                                Spacer()
                                Text(count.formatted()).foregroundStyle(.secondary)
                            }
                            Divider()
                        }
                        Button { requestReview() } label: { aboutRow(String(localized: "Rate the App"), icon: "star") }
                        Divider()
                        Link(destination: config.supportURL) { aboutRow(String(localized: "Support"), icon: "questionmark.circle") }
                        Divider()
                        Link(destination: config.termsURL) { aboutRow(String(localized: "Terms & Conditions"), icon: "doc.text") }
                        Divider()
                        Link(destination: config.privacyURL) { aboutRow(String(localized: "Privacy Policy"), icon: "hand.raised") }
                        ForEach(config.additionalLinks) { link in
                            Divider()
                            Link(destination: link.url) { aboutRow(link.title, icon: link.systemImage) }
                        }
                    }
                    .buttonStyle(.plain)
                    .padding(14)
                    .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
                    Text(config.copyrightText)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(24)
                .frame(maxWidth: 460)
                .frame(maxWidth: .infinity)
            }
            Divider()
            HStack {
                Spacer()
                Button("Done") { dismiss() }
                    .buttonStyle(.borderedProminent)
                    .tint(accent)
                    .foregroundStyle(onAccent)
                    .keyboardShortcut(.defaultAction)
            }
            .padding(14)
        }
        .background {
            if let background { background }
        }
        .alert(item: $tipResult) { result in
            Alert(title: Text(result.title), message: Text(result.message), dismissButton: .default(Text("OK")))
        }
    }

    private func coffeeButton(productID: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                Task { await purchaseCoffee(productID: productID) }
            } label: {
                HStack(spacing: 10) {
                    Label(config.tipTitle, systemImage: config.tipSystemImage)
                        .fontWeight(.semibold)
                    Spacer(minLength: 8)
                    if purchasing {
                        ProgressView().controlSize(.small)
                    } else if let tipPrice {
                        Text(tipPrice).monospacedDigit()
                    }
                }
                .padding(12)
                .foregroundStyle(onAccent)
                .background(accent, in: RoundedRectangle(cornerRadius: 10))
                .contentShape(.interaction, RoundedRectangle(cornerRadius: 10))
            }
            .buttonStyle(.plain)
            .disabled(purchasing)
            Text("Leave a one-time tip to support \(config.appName).")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .task(id: productID) {
            tipPrice = nil
            let product = (try? await Product.products(for: [productID]))?.first
            guard !Task.isCancelled else { return }
            tipPrice = product?.displayPrice
        }
    }

    private func aboutRow(_ title: String, icon: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .foregroundStyle(accent)
                .frame(width: 18)
                .accessibilityHidden(true)
            Text(title)
                .foregroundStyle(.primary)
            Spacer()
        }
        .contentShape(Rectangle())
    }

    private func purchaseCoffee(productID: String) async {
        guard !purchasing else { return }
        purchasing = true
        defer { purchasing = false }
        if let result = await KappzCoffeeTip.purchase(productID: productID, appName: config.appName) {
            tipResult = TipResult(title: result.title, message: result.message)
        }
    }
}
