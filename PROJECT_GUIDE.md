# Tariq Medical Store — Complete Project Explanation & Architecture Guide

**Tariq Medical Store** is a Flutter (Material 3) pharmacy management mobile application designed for a medical store located in **Main Bazaar, Hujra Shah Muqeem**, built using **MVVM (Model – View – ViewModel)** architecture and connected to **Cloud Firestore**.

- **Platform:** Android (Flutter Material 3)
- **Architecture:** MVVM (`Model` → `ViewModel` → `View`) bound with `Provider` (`provider: ^6.1.2`)
- **Backend / Database:** Firebase Cloud Firestore (`cloud_firestore: ^7.2.0`, 20 collections) + Firebase Auth (`firebase_auth: ^7.1.0`)
- **Formatting & Dates:** `intl: ^0.19.0` (Pakistani Rupee formatted as `Rs 1,250`)

---

## 1. MVVM Layered Architecture & Folder Structure

The app strictly separates **Model (Data & Cloud Firestore)**, **ViewModel (State, Validation & Business Logic)**, and **View (UI Screens)**:

```text
┌───────────────────┐     observes & binds     ┌──────────────────────────────┐     reads/writes     ┌───────────────────────────────┐
│   VIEW (Screens)  │ ◀─────────────────────── │  VIEWMODEL (lib/viewmodels/) │ ◀─────────────────── │   MODEL (Models + Firestore)  │
│   lib/screens/    │ ───────────────────────▶ │  BaseViewModel + *ViewModel  │ ───────────────────▶ │ lib/data/models/ & firebase/  │
└───────────────────┘      user actions        └──────────────────────────────┘    real-time sync    └───────────────────────────────┘
                                                            │
                                                            ▼
                                                Core (StockRules, RoleGuard, Validators)
```

### Folder Breakdown (`lib/`)
- **`lib/main.dart`**: Initializes Firebase (`Firebase.initializeApp`), starts `FirestoreService.initAll()`, attaches real-time snapshot listeners to ViewModels, registers all 8 `ChangeNotifierProvider` ViewModels in `MultiProvider`, configures `AppTheme.lightTheme`, attaches an app-wide `Listener` for inactivity auto-logout, and defines the `onGenerateRoute` router.
- **`lib/viewmodels/`** *(MVVM ViewModel Layer — `BaseViewModel` + 8 module ViewModels)*:
  - `base_view_model.dart` — Shared `BaseViewModel` with `ViewState` (`idle`, `busy`, `error`, `success`), `isLoading`, `errorMessage`, `runBusy(...)`, and safe disposal notifications.
  - `auth_view_model.dart`, `inventory_view_model.dart`, `billing_view_model.dart`, `supplier_view_model.dart`, `prescription_view_model.dart`, `finance_view_model.dart`, `reports_view_model.dart`, `settings_view_model.dart`.
- **`lib/core/`** *(Centralized design & domain rules)*:
  - `app_colors.dart`, `app_theme.dart`, `stock_rules.dart`, `formatters.dart`, `validators.dart`, `role_guard.dart`.
- **`lib/data/models/`** *(11 data models with `toMap()` / `fromMap()` Firestore serialization)*:
  - `user_model.dart`, `medicine_model.dart`, `batch_model.dart`, `category_model.dart`, `supplier_model.dart`, `purchase_order_model.dart`, `sale_model.dart`, `prescription_model.dart`, `finance_model.dart`, `settings_model.dart`, `audit_model.dart`.
- **`lib/data/firebase/`** *(Cloud Firestore Layer — 20 collections + real-time listeners)*:
  - `firestore_collections.dart`, `firestore_sync_base.dart`, `firestore_service.dart`, and 7 `Firestore*Repository` implementations (`Inventory`, `Billing`, `Supplier`, `Prescription`, `Finance`, `Staff`, `Settings`).
- **`lib/data/repositories/`** *(Abstract repository contracts, in-memory test mocks `Mock*Repository`, and `demo_data.dart`)*.
- **`lib/widgets/`** *(6 reusable UI components)*.
- **`lib/screens/`** *(61 View files organized by module)*.

---

## 2. App Startup, Authentication & Navigation Flow

### Startup & Authentication Flow
1. On startup, `TariqMedicalStoreApp` checks `auth.isFirstRunCompleted` (from `SettingsRepository`):
   - **First run (`false`):** Opens `FirstRunOwnerSetupScreen` (`/first-run`), where the store owner creates their name, username, phone, and password.
   - Submitting calls `AuthViewModel.setupOwner(...)`, generates a one-time recovery code (e.g. `XXXX-XXXX-XXXX`), sets `isFirstRunCompleted = true`, and opens `RecoveryCodeScreen` (`/recovery-code`). The user must acknowledge saving the code before entering the main app (`/main`).
   - **Subsequent launches (`true`):** Opens `LoginScreen` (`/login`).
2. **Password Recovery:** From `LoginScreen`, tapping **Forgot Password?** opens `ForgotPasswordScreen` (`/forgot-password`). If the owner provides the correct username + current recovery code, `AuthViewModel.resetPasswordWithRecoveryCode(...)` updates the password, invalidates the old recovery code, generates a brand new one, and displays it on `NewRecoveryCodeScreen` (`/new-recovery-code`).
3. **Inactivity Auto-Logout:** Every tap/pointer interaction resets a `Timer` in `AuthViewModel` (`autoLogoutMinutes` in Store Settings, default `10` minutes, `0` disables it). When the timer expires, `AuthViewModel.logout()` clears the session and `navigatorKey` navigates to `/login`.

### Main Shell Navigation (`lib/screens/shell/main_shell_screen.dart`)
Once signed in, `MainShellScreen` renders an `IndexedStack` with **4 bottom navigation tabs**:
1. **Home** (`DashboardScreen`)
2. **Sale** (`NewSaleScreen`)
3. **Stock** (`StockHomeScreen`)
4. **Alerts** (`NotificationsScreen`) — shows a live red `Badge` with the count of low-stock medicines + near-expiry batches + expired batches.

- **Back Button Rule:** `PopScope` intercepts the device Back button whenever `_currentIndex != 0` and switches back to the **Home** tab first before allowing app exit.
- **Side Menu (`AppDrawer`):** Accessible via the hamburger icon on all 4 tabs. Displays store name, address, logged-in user name, and role chip (`Owner` or `Staff`).
  - **Everyone sees:** Dashboard, Prescriptions, Controlled Drugs, Profile, Logout.
  - **Owner Only section:** Purchasing & Suppliers, Finance & Cash Register, Reports & Analytics, Staff & Settings.
  - **Real Owner only:** Developer Tools (`/dev-tools`).

---

## 3. Role-Based Access Control (`Owner` vs `Staff`)

- **Owner (`UserRole.owner`):** Full access to all modules, profit metrics, purchase prices, delete actions, staff management, reports, and settings.
- **Staff (`UserRole.staff`):** Can use Dashboard (with **Today's Profit** hidden), Notifications, Billing & Sales, Inventory (can view, add, and edit, but **cannot delete** and **cannot see purchase prices**), Prescriptions, Controlled Drugs, and Profile.
- **Page-Level Enforcement (`RoleGuard`):** Every owner-only screen wraps its scaffold in `RoleGuard`. If a staff member attempts to open an owner-only route, `RoleGuard` redirects back to the Dashboard and shows the SnackBar:
  > `"This page is for the owner only."`
- **Safe Role Switching in Developer Tools:** `AuthViewModel` tracks both `_currentUser` and an optional `_previewRole` (`isRealOwner` vs `effectiveRole`). When a real logged-in owner switches to **Staff** inside `DeveloperToolsScreen`, the entire UI behaves as Staff (hiding profit, prices, delete buttons, and triggering `RoleGuard` on Purchasing/Finance/Reports/Settings), while `DeveloperToolsScreen` (`allowRealOwner: true`) remains reachable so the owner can switch back to **Owner** at any time. A real Staff account has `isRealOwner == false` and never sees Developer Tools.

---

## 4. Core Business Logic (`lib/core/stock_rules.dart`)

1. **Smallest Unit Storage & Pack + Loose Display:**
   - All batch quantities are stored in the smallest unit (e.g., individual tablets).
   - `StockRules.formatStockDisplay(...)` formats totals into human-readable packs + loose units, such as `"3 Strips + 4 Tablets"` or `"5 Bottles"`.
2. **Pack vs Loose Selling:**
   - `PackType.strip` defaults `isLooseEnabled` to `true`; `PackType.bottle` (and other container types) default to `false`.
   - Dosage form options (`DosageForm` enum): `Tablet`, `Capsule`, `Syrup`, `Injection`, `Cream`, `Drops`, `Other`.
3. **Sellable vs Expired Stock:**
   - `StockRules.isBatchExpired(expiryDate)` checks if a batch's date is before today.
   - `StockRules.sellableStockUnits(batches)` sums **only non-expired batches** — expired stock is never counted as sellable and can never be sold.
   - `StockRules.isBatchNearExpiry(expiryDate, thresholdDays: nearExpiryDays)` checks batches expiring within `30` days by default (configurable in Store Settings).
4. **Low Stock Evaluation:**
   - Minimum stock (`minimumStockPacks`) is set in packs.
   - `StockRules.evaluateStatus(...)` marks a medicine as `Out of stock`, `Expired stock`, `Low stock` (when `sellableUnits <= minimumStockPacks * unitsPerPack`), `Near expiry`, or `In stock`, rendered via `AlertChip.fromStatus(...)`.
5. **FEFO (First Expired, First Out) Deduction:**
   - During checkout, `BillingViewModel.finalizeSale(...)` calls `StockRules.allocateFEFO(...)`, sorting non-expired batches by earliest `expiryDate` first and deducting units across batches in order.
6. **Integrity Guards:**
   - **Units per pack lock:** `StockRules.canEditUnitsPerPack(batches)` prevents changing `unitsPerPack` in `AddEditMedicineScreen` if `totalStockUnits > 0`.
   - **Delete locks:** Only Owner can delete; a medicine can only be deleted when total stock is `0` (`canDeleteMedicine`), and a category can only be deleted when it contains `0` medicines (`canDeleteCategory`).
   - **Batch expiry guard:** `StockRules.isValidBatchExpiry(...)` rejects any new batch with a past expiry date in `AddBatchScreen` and `GoodsReceivedScreen`.

---

## 5. How Key Workflows Work End-to-End

### A. Billing & Sales Flow (No Saved Customers / No Udhaar)
1. **New Sale (`NewSaleScreen`):**
   - Optional **Customer Name** text input at the top (`Walk-in Customer` is used automatically if left blank).
   - Search medicine by brand name, generic formula, or barcode (or tap the scanner icon to use `BarcodeScannerScreen`).
   - Select **Full Pack** or **Loose Unit** (when enabled) and quantity; `BillingViewModel.addItem(...)` checks available sellable stock before adding to the cart.
   - Apply a flat Rs discount if needed, or tap the pause icon to park the invoice into **Held Bills** (`HeldBillsScreen`) and resume it later.
2. **Checkout & Payment (`PaymentScreen`):**
   - Choose **Cash** (with quick cash chips and automatic change calculation), **Card**, or **Split (Cash+Card)**.
   - Tapping **Complete Sale & Print Receipt** runs `BillingViewModel.validateAndCompletePayment(...)` → `finalizeSale(...)`:
     - Generates sequential invoice number (`INV-1001`, `INV-1002`, ...).
     - Deducts stock via FEFO and computes estimated COGS for owner profit analytics.
     - If any sold item has `isControlled == true`, automatically records an entry in the **Controlled Drug Register**.
     - Clears the active cart and navigates to `ReceiptPreviewScreen` (80 mm thermal layout).
3. **History & Returns (`SalesHistoryScreen` → `InvoiceDetailScreen` → `SalesReturnScreen` → `ReturnConfirmationRefundScreen`):**
   - Look up past invoices by number or customer name, choose item quantities and return reason, select **Cash Refund** or **Medicine Replacement / Exchange**, and optionally restock non-damaged items back to inventory.

### B. Purchasing & Receiving Stock (Owner Only)
1. Manage distributors in `SuppliersListScreen` / `AddEditSupplierScreen` and view balances/statements in `SupplierProfileLedgerScreen`.
2. Create purchase orders (`PO-2001`, ...) in `NewPurchaseOrderScreen` (`PurchaseOrdersScreen`).
3. Record deliveries in `GoodsReceivedScreen`: automatically creates a new `Batch` in `InventoryViewModel`, adds the payable amount to the supplier's ledger, and marks any linked PO as `Received`.
4. Return near-expiry or damaged batches via `PurchaseReturnScreen` (deducts batch units and posts a debit note on the supplier ledger) and record payouts via `SupplierPaymentScreen`.

### C. Prescriptions & Controlled Drugs
- `PrescriptionsScreen` logs doctor prescriptions (`RX-5001`) linking a patient, doctor (`DoctorsScreen`), and prescribed medicines.
- `ControlledDrugRegisterScreen` displays the compliance log of all controlled medications dispensed (both from `BillingViewModel` sales and demo data), including patient, doctor, reference number, dispensed units, remaining store units, and dispensing staff.

### D. Finance, Reports & Store Settings (Owner Only)
- **Finance:** `CashRegisterScreen` opens a shift with an opening float and closes it against physically counted cash, using `FinanceViewModel` to calculate cash sales since shift start, cash expenses, expected drawer cash, and over/short variance, automatically creating a `DailyClosingSummary` (`DailyClosingSummaryScreen`). `ExpensesScreen` / `AddExpenseScreen` track store expenses, and `ProfitAndLossScreen` computes Revenue, COGS, Gross Profit, Expenses, and Net Profit.
- **Reports:** `ReportsHomeScreen` provides 6 detailed owner reports (`Sales`, `Purchase`, `Stock Valuation`, `Expiry Risk`, `Profit Margin`, `Staff Performance`) with timeframe filtering via `ReportsViewModel`.
- **Staff & Settings:** `StoreProfileSettingsScreen` updates store name, address, phone, receipt footer, `nearExpiryDays` (syncing immediately to `InventoryViewModel`), and `autoLogoutMinutes`. Also links to `StaffListScreen` / `AddEditStaffScreen`, `BackupRestoreScreen`, and `ActivityLogScreen`.

---

## 6. Complete Screen & Route Inventory (61 Screen Files)

| Module | Count | Screens & Routes |
| :--- | :---: | :--- |
| **Shell & Dev** | 2 | `MainShellScreen` (`/main`), `DeveloperToolsScreen` (`/dev-tools`, Real Owner) |
| **1. Auth** | 5 | `FirstRunOwnerSetupScreen` (`/first-run`), `RecoveryCodeScreen` (`/recovery-code`), `LoginScreen` (`/login`), `ForgotPasswordScreen` (`/forgot-password`), `NewRecoveryCodeScreen` (`/new-recovery-code`) |
| **2. Dashboard & Alerts** | 3 | `DashboardScreen` (`/dashboard`), `NotificationsScreen` (`/notifications`), `ProfileScreen` (`/profile`) |
| **3. Inventory** | 14 | `StockHomeScreen` (`/inventory`), `MedicinesListScreen` (`/medicines`), `AddEditMedicineScreen` (`/add-medicine`, `/edit-medicine`), `MedicineDetailScreen` (`/medicine-detail`), `CategoriesScreen` (`/categories`), `BatchesListScreen` (`/batches`), `AddBatchScreen` (`/add-batch`), `StockAdjustmentScreen` (`/stock-adjustment`), `LowStockScreen` (`/low-stock`), `ExpiryScreen` (`/expiry`), `DisposalScreen` (`/disposal`), `SubstitutesSearchScreen` (`/substitutes`), `StockAuditScreen` (`/stock-audit`), `BarcodeLabelsScreen` (`/barcode-labels`) |
| **4. Billing & Sales** | 9 | `NewSaleScreen` (`/new-sale`), `PaymentScreen` (`/payment`), `ReceiptPreviewScreen` (`/receipt-preview`), `HeldBillsScreen` (`/held-bills`), `SalesHistoryScreen` (`/sales-history`), `InvoiceDetailScreen` (`/invoice-detail`), `SalesReturnScreen` (`/sales-return`), `ReturnConfirmationRefundScreen` (`/return-refund-confirmation`), `BarcodeScannerScreen` (`/barcode-scanner`) |
| **5. Purchasing (Owner)** | 8 | `SuppliersListScreen` (`/purchasing`, `/suppliers`), `AddEditSupplierScreen` (`/add-supplier`, `/edit-supplier`), `SupplierProfileLedgerScreen` (`/supplier-profile`), `PurchaseOrdersScreen` (`/purchase-orders`), `NewPurchaseOrderScreen` (`/new-po`), `GoodsReceivedScreen` (`/goods-received`), `PurchaseReturnScreen` (`/purchase-return`), `SupplierPaymentScreen` (`/supplier-payment`) |
| **6. Prescriptions** | 3 | `PrescriptionsScreen` (`/prescriptions`), `DoctorsScreen` (`/doctors`), `ControlledDrugRegisterScreen` (`/controlled-drugs`) |
| **7. Finance (Owner)** | 5 | `CashRegisterScreen` (`/finance`, `/cash-register`), `DailyClosingSummaryScreen` (`/daily-closing`), `ExpensesScreen` (`/expenses`), `AddExpenseScreen` (`/add-expense`), `ProfitAndLossScreen` (`/profit-and-loss`) |
| **8. Reports (Owner)** | 7 | `ReportsHomeScreen` (`/reports`), `SalesReportScreen` (`/sales-report`), `PurchaseReportScreen` (`/purchase-report`), `StockReportScreen` (`/stock-report`), `ExpiryReportScreen` (`/expiry-report`), `ProfitReportScreen` (`/profit-report`), `StaffPerformanceReportScreen` (`/staff-performance-report`) |
| **9. Staff & Settings (Owner)** | 5 | `StoreProfileSettingsScreen` (`/settings`, `/store-settings`), `StaffListScreen` (`/staff-list`), `AddEditStaffScreen` (`/add-staff`, `/edit-staff`), `BackupRestoreScreen` (`/backup-restore`), `ActivityLogScreen` (`/activity-log`) |

---

## 7. Demo Data Behavior

- The application connects to **Cloud Firestore** (`tariq-medical-store`) across 20 collections (`store_settings`, `users`, `categories`, `medicines`, `batches`, `stock_adjustments`, `sales`, `held_bills`, `sale_returns`, `suppliers`, `supplier_ledger`, `purchase_orders`, `purchase_returns`, `doctors`, `prescriptions`, `controlled_drug_entries`, `cash_registers`, `expenses`, `daily_closings`, `activity_logs`).
- Opening **Developer Tools** (AppBar icon or Drawer → **Developer Tools**) and tapping **Load Demo Data** calls `SettingsViewModel.loadDemoDataWithSync(...)` to populate & sync all 20 collections:
  - 8 categories and 17 realistic medicines (`Panadol 500mg`, `Panadol Extra`, `Calpol 120mg Syrup`, `Augmentin 625mg`, `Brufen 400mg`, `Flagyl 400mg`, `Disprin 300mg`, `Rizek 20mg`, controlled `Lexotanil 3mg` & `Rivotril 2mg`, near-expiry `Arinac Forte`, out-of-stock `Loprin 75mg`, expired `Amoxil 500mg`, etc.)
  - 18 batches covering every stock and expiry state (including 2 Panadol batches for FEFO verification)
  - 4 suppliers, 3 doctors, 2 prescriptions, 2 controlled drug register entries, 3 sample invoices, 2 expenses, 2 purchase orders, an open cash register float, 2 demo staff accounts (`ali` / `123` and `usman` / `123`), and activity logs.
- Tapping **Clear Demo Data** resets all repositories back to an empty state while preserving the owner account.

---

## 8. Running, Testing & Building

```bash
# Static analysis (verified 0 issues)
dart analyze lib test

# Unit & widget tests (test/widget_test.dart)
flutter test

# Run on a connected Android device
flutter run

# Build Android release APK
flutter build apk --release
```

