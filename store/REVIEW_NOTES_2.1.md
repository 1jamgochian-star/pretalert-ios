# Răspuns Guideline 2.1 — Information Needed (12-04)
Se lipește în App Store Connect → App Review Information → Notes, apoi Resubmit.
Înregistrarea video: atașată în Notes / ca fișier la răspunsul din Resolution Center.

---

1. SCREEN RECORDING
The attached recording was captured on a physical iPhone, using build 5. It starts with launching the app and shows the typical flow: Home → "Magazine" (in-app store browser: Altex) → opening a product → the native price-history panel → optional Sign in with Apple → searching a product and setting a price alert → "Scanează" (barcode scanner, two products) → Profile → account deletion.
The app has no user-generated content, no paid content and no In-App Purchases.

2. PURPOSE AND TARGET AUDIENCE
Preț Alert is a free price-history tracker for Romanian online shoppers. Romanian stores often advertise "discounts" calculated from inflated reference prices. The app shows the real price history of a product (current price, historical minimum and maximum, a Swift Charts graph) so the user can see whether a discount is real before buying, and compare the same product across 300+ Romanian stores.
Target audience: adult consumers in Romania who shop online.

3. HOW TO ACCESS THE MAIN FEATURES
No login is required; every feature works without an account.
- "Magazine" tab: choose a store (e.g. Altex) → open any product (e.g. a laptop) → a native panel appears at the bottom with the current price, min/max and the price chart.
- "Scanează" tab: scan the barcode (EAN) of any product → the app opens its price history.
- "Acasă" tab: search for a product by name and see its price history.
- Optional account (to save favorites and price alerts): Sign in with Apple, or Google via ASWebAuthenticationSession.
- Account deletion: after signing in, open Profil → "Ștergere Cont" → confirm. Deletion is immediate and permanent.

4. EXTERNAL SERVICES
- Our own backend at pretalert.ro (price database, search, product lookup API).
- Price data: product feeds from the affiliate networks 2Performant and Profitshare, and publicly available product pages of the stores.
- Authentication: Sign in with Apple; Google Sign-In (OAuth, via ASWebAuthenticationSession).
- Cloudflare (CDN / network protection for pretalert.ro).
- Apple VisionKit for barcode scanning — processed on the device, the image is never uploaded.
- Meta (Facebook) SDK, FacebookCore only, since version 1.4: measures app installs coming from our Meta ads. It is started ONLY after the user taps "Allow" in the App Tracking Transparency prompt (shown once, after the notifications question). If the user does not allow tracking, the SDK is not initialized and nothing is sent to Meta. Declared in App Privacy as Device ID used for tracking (third-party advertising).
- No payment processors, no ad-serving SDKs, no other analytics SDKs, no AI services inside the app.
- Revenue: some store links are affiliate links; the user pays nothing extra and the price shown is the store's own price.

5. REGIONAL DIFFERENCES
The content is about Romanian stores and is in Romanian. The app works the same in every region where it is available; there are no region-specific features. (China mainland is not selected.)

6. REGULATED INDUSTRY / THIRD-PARTY MATERIAL
The app does not operate in a regulated industry (no finance, health, gambling or similar). It does not sell anything; purchases happen on the stores' own websites. Store names are used only to identify the stores in the in-app browser; prices are factual public information. We are an approved affiliate of the stores reached through 2Performant and Profitshare.
