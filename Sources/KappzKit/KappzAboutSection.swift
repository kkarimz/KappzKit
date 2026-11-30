import SwiftUI
import StoreKit

public enum KappzCoffeeTip {
    public static let defaultTitle = "Feed the tip jar"

    public static var defaultProductID: String? {
        Bundle.main.bundleIdentifier.map { "\($0.replacingOccurrences(of: "-", with: "_")).coffee" }
    }

    public static func priceLabel(_ displayPrice: String) -> String {
        "\(displayPrice) ☕"
    }

    public static func title(displayPrice: String?) -> String {
        guard let displayPrice else { return defaultTitle }
        return "\(defaultTitle) · \(priceLabel(displayPrice))"
    }

    public static func displayPrice(productID: String? = defaultProductID) async -> String? {
        guard let productID, !productID.isEmpty else { return nil }
        return (try? await Product.products(for: [productID]))?.first?.displayPrice
    }

    @MainActor
    public static func purchase(
        productID: String? = defaultProductID,
        appName: String? = nil,
        localizationBundle: Bundle = .main,
        performPurchase: (@MainActor (Product) async throws -> Product.PurchaseResult)? = nil
    ) async -> (title: String, message: String)? {
        func localized(_ key: String.LocalizationValue) -> String {
            String(localized: key, bundle: localizationBundle)
        }

        guard let productID, !productID.isEmpty else {
            return (localized("Unavailable"), localized("Tip option is not available right now. Please try again later."))
        }
        let resolvedName = appName
            ?? (Bundle.main.infoDictionary?["CFBundleDisplayName"] as? String)
            ?? (Bundle.main.infoDictionary?["CFBundleName"] as? String)
            ?? "this app"
        do {
            let products = try await Product.products(for: [productID])
            guard let product = products.first else {
                return (localized("Unavailable"), localized("Tip option is not available right now. Please try again later."))
            }
            let result: Product.PurchaseResult
            if let performPurchase {
                result = try await performPurchase(product)
            } else {
                #if os(visionOS)
                return (localized("Unavailable"), localized("Tip option is not available right now. Please try again later."))
                #else
                result = try await product.purchase()
                #endif
            }
            switch result {
            case .success(let verification):
                if case .verified(let transaction) = verification {
                    await transaction.finish()
                    return (localized("Thank You!"), localized("Thanks for supporting \(resolvedName)!"))
                }
                return (localized("Verification Failed"), localized("Your purchase could not be verified."))
            case .pending:
                return (localized("Purchase Pending"), localized("Your purchase is waiting for approval."))
            case .userCancelled:
                return nil
            @unknown default:
                return nil
            }
        } catch {
            return (localized("Purchase Failed"), error.localizedDescription)
        }
    }
}

public struct KappzAboutSection: View {
    public let config: KappzConfiguration
    #if !os(tvOS)
    @Environment(\.requestReview) private var requestReview
    #endif
    #if os(visionOS)
    @Environment(\.purchase) private var purchase
    #endif
    @State private var tipDisplayPrice: String?
    @State private var isPurchasingTip = false
    @State private var tipAlertTitle: String?
    @State private var tipAlertMessage: String?

    public init(config: KappzConfiguration = KappzConfiguration()) {
        self.config = config
    }

    private var actionLinkColor: Color {
        #if os(macOS)
        Color(nsColor: .linkColor)
        #else
        Color.accentColor
        #endif
    }

    public var body: some View {
        Section {
            if let count = config.recordsCount, let title = config.recordsTitle {
                HStack {
                    Label(title, systemImage: "list.number")
                    Spacer()
                    Text("\(count)")
                        .foregroundStyle(.secondary)
                }
            }

            HStack {
                Label("Version", systemImage: "info.circle")
                Spacer()
                Text(config.formattedVersion)
                    .foregroundStyle(.secondary)
            }

            #if !os(tvOS)
            Button {
                requestReview()
            } label: {
                Label("Rate the App", systemImage: "star.fill")
                    .foregroundStyle(actionLinkColor)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            #endif

            if let tipProductID = config.tipProductID, !tipProductID.isEmpty {
                Button {
                    Task { await purchaseTip(productID: tipProductID) }
                } label: {
                    HStack {
                        Label(config.tipTitle, systemImage: config.tipSystemImage)
                            .foregroundStyle(actionLinkColor)
                        Spacer()
                        if isPurchasingTip {
                            ProgressView()
                                .controlSize(.small)
                        } else if let tipDisplayPrice {
                            Text(KappzCoffeeTip.priceLabel(tipDisplayPrice))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(isPurchasingTip)
                .task(id: tipProductID) {
                    await loadTipPrice(productID: tipProductID)
                }
            }

            Link(destination: config.supportURL) {
                Label("Support", systemImage: "questionmark.circle.fill")
            }

            Link(destination: config.termsURL) {
                Label("Terms & Conditions", systemImage: "doc.text.fill")
            }

            Link(destination: config.privacyURL) {
                Label("Privacy Policy", systemImage: "hand.raised.fill")
            }

            ForEach(config.additionalLinks) { link in
                Link(destination: link.url) {
                    Label(link.title, systemImage: link.systemImage)
                }
            }
        } header: {
            Text("About")
        } footer: {
            Text(config.copyrightText)
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .alert(tipAlertTitle ?? "", isPresented: Binding(
            get: { tipAlertMessage != nil },
            set: { if !$0 { tipAlertMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(tipAlertMessage ?? "")
        }
    }

    @MainActor
    private func loadTipPrice(productID: String) async {
        tipDisplayPrice = await KappzCoffeeTip.displayPrice(productID: productID)
    }

    @MainActor
    private func purchaseTip(productID: String) async {
        isPurchasingTip = true
        defer { isPurchasingTip = false }
        #if os(visionOS)
        let outcome = await KappzCoffeeTip.purchase(productID: productID, appName: config.appName,
                                                    performPurchase: { try await purchase($0) })
        #else
        let outcome = await KappzCoffeeTip.purchase(productID: productID, appName: config.appName)
        #endif
        if let outcome {
            tipAlertTitle = outcome.title
            tipAlertMessage = outcome.message
        }
    }
}
