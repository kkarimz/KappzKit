# KappzKit

Reusable Swift Package providing standardized **About**, **Settings**, and **Legal** sections for all Kappz LLC iOS and macOS applications.

## Features
- Standardized About Section (`KappzAboutSection`) compatible with SwiftUI `List` and `Form`.
- Full-screen / Modal Sheet view (`KappzAboutView`).
- Dynamic bundle version & build detection.
- App review prompt via StoreKit (`requestReview`).
- Built-in links for Kappz LLC Support, Terms of Service, and Privacy Policy.
- Fully accessible with Dynamic Type and Dark Mode.

## Usage

```swift
import SwiftUI
import KappzKit

// Directly embed inside a List / Form:
KappzAboutSection(config: KappzConfiguration(recordsCount: 42))

// Or present as a full sheet:
.sheet(isPresented: $showAbout) {
    KappzAboutView(
        config: KappzConfiguration(
            appName: "Example App",
            tipProductID: "com.kappz.example.coffee"
        ),
        subtitle: "A short description of the app",
        appIcon: Image("BrandLogo"),
        accent: .yellow,
        onAccent: .black
    )
}
```


The sheet uses the host app’s bundle name, marketing version, and build number
by default. Override them with `appName`, `appVersion`, and `buildNumber` on
`KappzConfiguration`. Pass the app’s image asset as `appIcon` and optionally
set the sheet’s `background`, `accent`, and `onAccent` colors.

The About views hide the tip row by default. For a free app with a registered
tip and no other in-app purchases, pass the exact App Store Connect product ID
as `tipProductID`. Use `KappzCoffeeTip.defaultProductID` when the registered ID
follows the bundle identifier plus `.coffee` convention. StoreKit supplies the
localized price and handles the purchase.

Paid apps and apps that sell other in-app purchases should omit `tipProductID`.
When upgrading, existing free apps with an approved tip need to pass their
product ID explicitly to keep showing the row.
