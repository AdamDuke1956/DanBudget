# DanBudget

> A smart budget, commitment, and debt payoff planner designed for young adults. Built with Flutter & Riverpod.

---

## Features

- **Warm Clarity Senior-Friendly Redesign, Calm Animations & Cleanups (v2.1.0)**: Complete `ui-ux-pro-max`-guided visual overhaul replacing translucent dark glass with warm alabaster light mode (default) and high-contrast slate dark mode (both WCAG AAA `>= 7:1` text contrast), crisp bordered cards, larger base typography, generous 44–56dp touch targets, an in-app **Text size** selector (`Standard` / `Large` / `Extra large`) in Settings, a solid anchored bottom navigation bar, friendly greetings, calm reduced-motion-safe animations (`AnimatedStatusPill`, `SoftPulseHalo`, `SaveButton` celebration confirmation, enhanced `FadeSlideIn`), simplified plain-language Backup & Restore dialogs, and removal of the notification test detector sample and unused widget files.
- **Fluid Motion System, Glass Shimmers & Tactile Micro-Interactions (v2.0.6)**: Built a `ui-ux-pro-max`-guided reusable motion toolkit (`GlassShimmerSkeleton`, `GlassSheenOverlay`, `CelebrationBurst`, `AnimatedCountText`, `DirectionalSlideSwitcher`) with strict `RepaintBoundary` isolation and `MediaQuery.disableAnimationsOf` compliance; added directional tab slide transitions & springy bottom-nav icon pops, hero specular light-reflection sweeps, mount roll-up currency counters on primary totals, glass skeleton loaders across Home/Spend/Plan/Debts, checklist goal completion celebration bursts with glowing progress bars, animated Payoff Plan & DSR transitions, upgraded Health Score gradient ring with luminous arc tip, crisp calendar day-selection motion, and hardened `SaveButton` & `BiometricGuard` animation lifecycles.
- **Logical Rollover Payoff Plan, Monthly Necessities & Paginated Recent Activity (v2.0.5)**: Upgraded Debt Payoff Plan with true monthly rollover simulation (Snowball vs. Avalanche), interactive extra monthly payment chips (`+RM 0` to `+RM 500`), per-debt payoff milestones & calendar dates, months saved vs. minimums, and estimated carrying-interest comparison; separated ongoing monthly necessities (such as My50 Transit Pass and Monthly Internet Pass) from 12-month debt with automatic legacy normalization, a dedicated **Necessities** tab, smart suggestion banner, and 1-tap loan-to-necessity conversion; and added 5-item pagination with an interactive page indicator to Home's Recent Activity.
- **DanBudget 2.0 — Streamlined Glass UI, Reduced-Motion Animations & Accuracy Fixes (v2.0.0)**: Decluttered copy across Home, Spend, Debts, Tax, More, and Onboarding; smooth Light/Dark glass theme interpolation (`AppPalette.lerp`), sliding frosted-glass bottom navigation pill, tab-aware entrance transitions, animated cycle meter & radial financial health score ring, pull-to-refresh on Home, collapsible Spend filters, horizontal swipe calendar month transitions, future-date `"Plan day"` target editor, accurate annualized 18% SPayLater Debt Avalanche ranking with stored interest/balance overrides, memoized daily spending plan streams, and safe future-date clamping in expense entry.
- **Interactive Spending Calendar & Upcoming Commitments Forecast (v1.9.5)**: Tap any day on the calendar (from Home or Spend → Calendar) to inspect that day's spends, debt payments, commitments due, transfers, and inflows without scrolling through long lists, and view month-by-month upcoming SPayLater, loan, and recurring bill schedules with payoff dates and remaining balance drop-offs in Commitments → Upcoming.
- **Frosted Glass Redesign, Tactile Sound & Haptics, and SPayLater First-Payment Control (v1.9.0)**: Complete iOS-inspired frosted glass interface with static ambient aurora backdrops, floating blurred capsule navigation, smooth transitions, native Android sound effects and haptics (toggleable in More), redesigned inset-grouped forms, and statement-aware SPayLater billing cutoffs with one-tap first-payment month overrides.
- **Safe-to-Spend & Smart Allocation**: Calculates realistic daily and monthly spending limits based on your actual income and fixed obligations.
- **Commitments & Debt Tracking**: Track credit cards, personal loans, and buy-now-pay-later (e.g., SPayLater) installments with repayment simulations.
- **Financial Health Score**: Real-time health score assessment to keep your debt-to-income ratio and savings in check.
- **Multi-Currency Live FX Conversion & Notification Auto-Detection (v1.8.0)**: Log expenses, inflows, and transfers in USD, SGD, EUR, GBP, JPY, and 150+ currencies with automatic live MYR conversion (with offline SQLite rate caching) and Android bank/e-wallet/Wise/PayPal foreign-currency notification auto-detection.
- **Account & Cash Management**: Monitor "Money on Hand" across accounts and cash wallets with quick balance adjustments and transfers.
- **Malaysian Personal Income Tax Optimization Engine (LHDN Form BE — v1.6.0)**:
  - **6-Step Statutory Calculation**: Automatically computes Total Annual Gross Income, Statutory Reliefs (`Pelepasan Cukai`), Chargeable Income (`Pendapatan Bercukai`), Resident Progressive Tax Brackets (0% – 30%), Tax Rebates (RM400 Individual Rebate if Chargeable Income `<= RM35,000` + 1:1 Zakat/Fitrah Rebate), and Final Tax Payable / Refund (`PCB Paid - Final Calculated Tax`).
  - **11 Strict LHDN Relief Buckets & Sub-Caps**: Tracks Individual (RM9,000), Lifestyle / Gaya Hidup shared RM2,500 pot (including AI subscriptions like ChatGPT Plus, Claude Pro, GitHub Copilot), Sports & Fitness RM1,000 pot (excluding sports shoes/apparel), Medical & Healthcare RM10,000 pot (with RM1,000 sub-caps for Checkup/Mental Health, Dental, and Vaccinations), Medical/Education Insurance (RM4,000), Life Insurance & EPF (RM7,000 total / RM4,000 EPF sub-cap), PRS (RM3,000), Self Education (RM7,000 total / RM2,000 Upskilling sub-cap), SOCSO & EIS (RM350), SSPN Net Savings (RM8,000), and First-Time Homebuyer Loan Interest (up to RM7,000 / RM5,000).
  - **Receipt Auto-Classifier & Marginal Tax Impact Simulator**: Maps transactions to legal LHDN buckets, reports remaining cap headroom, calculates exact cash saved based on your marginal tax bracket, warns on saturated caps, and enforces the 7-year LHDN receipt retention alert.
- **Privacy & Security**: Built-in biometric lock and local-first data storage (Drift / SQLite) — your financial data stays securely on your device.
- **High-Contrast Warm Light & Dark Themes**: Switch seamlessly between Warm light (default) and High-contrast dark palettes, plus adjust in-app text size (`Standard`, `Large`, `Extra large`).

---

## Trying Out the App

### Option 1: Install the Android APK (Quickest)
You can directly download and install the pre-built APK without installing Flutter or Android Studio:
1. Go to the [Releases](https://github.com/AdamDuke1956/DanBudget/releases) section.
2. Download `DanBudget-v2.1.0.apk`.
3. Open the downloaded `.apk` file on your Android device to install.

### Option 2: Run from Source

#### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (3.7.2 or higher)
- Android Studio / VS Code with Flutter extension
- Connected physical device or emulator

#### Setup & Run
```bash
# Clone the repository
git clone https://github.com/AdamDuke1956/DanBudget.git
cd DanBudget

# Install dependencies
flutter pub get

# Run code generator for database models (if modifying schemas)
dart run build_runner build --delete-conflicting-outputs

# Run the app
flutter run
```

---

## Built With

- **Framework**: [Flutter](https://flutter.dev) (Dart)
- **State Management**: [Riverpod](https://riverpod.dev)
- **Local Database**: [Drift](https://drift.simonbinder.eu) (SQLite)
- **Charts & Visualizations**: [fl_chart](https://pub.dev/packages/fl_chart)
- **Security & Storage**: `flutter_secure_storage`, `local_auth`
- **Typography**: [Google Fonts](https://fonts.google.com)

---

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Feedback UAT Google Form Link:- (https://forms.gle/raVBpf8QP1p8RuV27)
