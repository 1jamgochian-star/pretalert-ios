# Fișa App Store — Preț Alert (iOS 1.0)

Se copiază în App Store Connect → aplicația → „App Store” / „App Information” / „App Privacy”.

## App Information
| Câmp | Valoare |
|---|---|
| Name (max 30) | `Preț Alert – istoric prețuri` |
| Subtitle (max 30) | `Reduceri reale, alerte de preț` |
| Bundle ID | `ro.pretalert.app` |
| SKU | `pretalert-ios-1` |
| Primary language | Romanian |
| Category | Shopping · secundar: Utilities |
| Content rights | Nu conține conținut terț licențiat (prețurile sunt fapte publice) |
| Age rating | toate întrebările „None” / „No” → **4+**. Secțiunea 18+ a site-ului e blocată în aplicație (SiteView.swift). „Unrestricted web access”: **No** — aplicația deschide doar pretalert.ro și magazinele din listă |

## Version 1.0
**Promotional text (max 170)**
> Vezi dacă reducerea e reală înainte să cumperi: istoricul prețului din sute de magazine online din România și alertă gratuită când prețul scade.

**Description**
> Preț Alert îți arată adevărul despre preț înainte să cumperi.
>
> Magazinele afișează des „−30%” față de un preț care a existat doar câteva zile. Noi urmărim prețurile zilnic, în peste 400 de magazine online din România, și îți arătăm graficul real: cât a costat produsul în ultimele luni, care a fost minimul și dacă reducerea de azi chiar e reducere.
>
> CE POȚI FACE
> • Cauți orice produs și vezi istoricul prețului, minimul și maximul înregistrate, cu data fiecăruia.
> • Navighezi direct în magazine din aplicație: pe pagina unui produs apare automat panoul Preț Alert cu prețul de acum, minimul, maximul și graficul.
> • Vezi dacă același produs e mai ieftin în alt magazin.
> • Pui o alertă gratuită și primești un email când prețul scade sub suma aleasă.
> • În magazinul fizic, scanezi codul de bare și vezi istoricul prețului online.
>
> FĂRĂ PROCENTE INVENTATE
> Considerăm reducere doar o scădere față de prețurile din ultimele 30 de zile, confirmată de mai multe citiri. Dacă nu putem confirma un preț, nu îl afișăm.
>
> Aplicația e gratuită. Contul e opțional: alertele merg și doar cu adresa de email.

**Keywords (max 100, fără spații după virgulă; fără mărci ale altora — ghidul 2.3.7)**
```
comparator,pret,preturi,reduceri,oferte,istoric,alerta,scaderi,cod de bare,magazine,cumparaturi
```

| Câmp | Valoare |
|---|---|
| Support URL | https://pretalert.ro/contact |
| Marketing URL | https://pretalert.ro |
| Privacy Policy URL | https://pretalert.ro/privacy |
| Copyright | `2026 Marius Jamgochian` (cont individual = numele de pe cont) |

## Capturi
iPhone 6,9" (1320×2868): workflow `build-simulator` cu `store: true` → artefactul „capturi”. Ordinea:
1. `3_produs_altex` — panoul de preț pe pagina magazinului (funcția nativă, cea mai puternică)
2. `1_acasa` · 3. `6_scaderi` · 4. `2_magazine` · 5. `5_cont`
(`4_scaneaza` NU: simulatorul n-are cameră și arată „Camera nu e disponibilă”.)

## App Privacy (nutrition label)
- Tracking: **No** (fără IDFA, fără SDK-uri de reclame; Ahrefs Analytics pe site e fără cookie-uri).
- Data collected:
  - Contact Info → **Email Address** — Linked to user · App Functionality (cont, alerte de preț).
  - Contact Info → **Name** — Linked · App Functionality (doar dacă îl dă Sign in with Apple).
  - Identifiers → **User ID** — Linked · App Functionality.
  - User Content → **Browsing History** — Not linked · App Functionality (URL-ul produsului din browserul de magazine → /api/ext/lookup).
  - User Content → **Search History** — Not linked · App Functionality + Analytics.
  - Usage Data → **Product Interaction** — Not linked · Analytics.
- Camera: imaginea se procesează pe telefon (VisionKit), nu se trimite ⇒ nu se declară.

## App Review Information
- Sign-in required: **No** (toate funcțiile merg fără cont).
- Notes (în engleză pentru recenzor):
> Preț Alert is a price-history tracker for Romanian online stores. No login is needed.
> Native features: (1) “Magazine” tab: an in-app browser for 300+ stores — on any product page a native panel shows the current price, the historical minimum/maximum and a Swift Charts price graph from our database; (2) “Scanează”: barcode scanner (VisionKit) that opens the price history of a product; (3) Sign in with Apple, and Google via ASWebAuthenticationSession.
> Try: Magazine → Altex → open any laptop → the price panel appears at the bottom.
> Account deletion: after signing in, open Profil (/profil) → “Ștergere Cont” → confirm. Deletion is immediate and permanent.
> The service is aimed at Romania; the app works from any country.
- Contact: numele, telefonul și emailul tău (le completezi tu).

## Export compliance
`ITSAppUsesNonExemptEncryption = NO` e deja în aplicație (doar HTTPS) ⇒ fără întrebări la fiecare build.
