//
//  ContentView.swift
//  weddingplanner
//
//  Created by Deyar Zakir on 23.09.25.
//

import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var dataManager = DataManager()
    @ObservedObject private var feedbackManager = FeedbackManager.shared
    @EnvironmentObject var notificationManager: NotificationManager
    @EnvironmentObject var subscriptionManager: SubscriptionManager
    @State private var selectedTab = ContentView.initialTab
    @State private var showOnboarding = false
    @State private var showPaywall = false
    @State private var paywallSource: Analytics.PaywallSource = .coldStart
    /// Set only when the paywall was opened by a feature gate that could not
    /// present its own upsell sheet.
    @State private var paywallGate: PremiumGate? = nil

    /// Timestamp (seconds since 1970) of the last cold-start paywall. Persisted
    /// so it survives relaunches — as @State it reset every launch and the
    /// paywall was shown on EVERY cold start.
    @AppStorage("lastColdStartPaywallAt") private var lastColdStartPaywallAt: Double = 0
    /// Observed only to rebuild the tab pages when Settings changes the currency.
    @AppStorage(BudgetCurrency.overrideKey) private var currencyOverride = ""

    /// At most one unprompted cold-start paywall per day.
    private let coldStartPaywallCooldown: TimeInterval = 24 * 60 * 60

    private var isPremiumUser: Bool { subscriptionManager.isSubscribed }

    private static var showsDebugWidgetGallery: Bool {
        #if DEBUG
        return UserDefaults.standard.bool(forKey: "debugWidgetGallery")
        #else
        return false
        #endif
    }

    /// Debug builds can open straight on a tab (`-debugTab 3`), which is how
    /// screens get checked in the simulator without driving the UI by hand.
    private static var initialTab: Int {
        #if DEBUG
        return min(max(UserDefaults.standard.integer(forKey: "debugTab"), 0), 4)
        #else
        return 0
        #endif
    }

    private var canShowColdStartPaywall: Bool {
        Date().timeIntervalSince1970 - lastColdStartPaywallAt >= coldStartPaywallCooldown
    }

    private func syncWinBackNotification() {
        WinBackNotificationManager.shared.sync(
            weddingDate: dataManager.wedding?.date,
            isSubscribed: isPremiumUser
        )
    }

    var body: some View {
        Group {
            if Self.showsDebugWidgetGallery {
                #if DEBUG
                DebugWidgetGallery()
                #endif
            } else if showOnboarding {
                OnboardingView {
                    // Onboarding completed callback
                    showOnboarding = false
                    // The paywall is the third page of the pre-paywall sequence
                    // (trial timeline → value recap → price), so it follows as
                    // quickly as the dismissal allows rather than feeling like a
                    // separate interruption after the app has appeared.
                    if !isPremiumUser {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                            paywallSource = .postOnboarding
                            paywallGate = nil
                            showPaywall = true
                        }
                    }
                }
                .environmentObject(dataManager)
            } else {
                ZStack {
                // Ultra minimal background
                Color(hex: "FAFAFA")
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    // Luxury header. The VStack already sits below the status
                    // bar, so a small inset is enough — 60pt on top of the safe
                    // area cost every tab a fifth of the screen.
                    LuxuryHeader()
                        .padding(.top, 10)
                        .padding(.horizontal, 24)

                    // Content
                    TabView(selection: $selectedTab) {
                        EmotionalDashboardView()
                            .tag(0)

                        // MoodBoardView()  // Temporarily disabled until Photo model fixed
                        //     .tag(1)

                        ProductionTimelineView()
                            .tag(1)

                        ProductionTeamView()
                            .tag(2)

                        ProductionGuestsView()
                            .tag(3)

                        ProductionFundsView()
                            .tag(4)
                    }
                    .tabViewStyle(PageTabViewStyle(indexDisplayMode: .never))
                    // Amounts are formatted inline on every screen, so a
                    // currency change in Settings has to rebuild the pages —
                    // a child whose inputs did not change would otherwise
                    // keep the old symbol until some unrelated redraw.
                    .id(currencyOverride)

                    // Ultra minimal navigation
                    LuxuryNavigation(selectedTab: $selectedTab)
                }
                }
                .preferredColorScheme(.light)
                .environmentObject(dataManager)
                .fullScreenCover(isPresented: $showPaywall) {
                    PaywallView(isPresented: $showPaywall, source: paywallSource, gate: paywallGate)
                }
                .sheet(isPresented: $feedbackManager.isPresented) {
                    FeedbackView()
                }
            }
        }
        .onAppear {
            dataManager.setup(modelContext: modelContext)
            feedbackManager.registerAppOpen()

            // Check if this is the first launch
            let hasCompletedOnboarding = UserDefaults.standard.bool(forKey: "hasCompletedOnboarding")
            if !hasCompletedOnboarding {
                showOnboarding = true
                // The post-onboarding paywall counts as today's impression, so a
                // cold-start paywall does not stack on top of it.
                lastColdStartPaywallAt = Date().timeIntervalSince1970
            } else {
                // Returning free users see the cold-start paywall at most once
                // per day instead of on every single launch.
                if !isPremiumUser && canShowColdStartPaywall {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        paywallSource = .coldStart
                        paywallGate = nil
                        showPaywall = true
                        lastColdStartPaywallAt = Date().timeIntervalSince1970
                    }
                }

                // Create a default wedding if none exists (for existing users)
                if !dataManager.hasWedding {
                    dataManager.createWedding(
                        coupleNames: "Emma & James",
                        date: Date().addingTimeInterval(180 * 24 * 60 * 60), // 6 months from now
                        budget: 50000,
                        guestCount: 150
                    )
                }
            }

            // Notification permission is NEVER requested from here. The single
            // request point is the primed screen in onboarding
            // (OnboardingNotificationScreen) — an unprimed prompt burns the
            // one-shot iOS dialog and tanks the opt-in rate.

            // Schedule daily motivation if permissions granted
            if notificationManager.hasPermission {
                notificationManager.scheduleRandomMotivation()
            }

            // T-60 win-back: reconciled on every launch, so a wedding date that
            // moved (or an expired trial) lands on the right day.
            syncWinBackNotification()

            // Countdown widget: make sure a snapshot exists before the user
            // ever opens the widget gallery.
            WidgetSync.sync(wedding: dataManager.wedding)

            // Gentle, infrequent feedback prompt for engaged users.
            // Defer so it never collides with onboarding / paywall flows.
            if !showOnboarding && !showPaywall && feedbackManager.shouldAutoPrompt() {
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                    if !showOnboarding && !showPaywall {
                        feedbackManager.requestFeedback()
                    }
                }
            }
        }
        .onChange(of: scenePhase) { _, phase in
            // Leaving the app is when the Home Screen widget gets looked at,
            // so that is when it is brought up to date.
            if phase != .active {
                WidgetSync.sync(wedding: dataManager.wedding)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("ChangeTab"))) { notification in
            if let userInfo = notification.userInfo,
               let tabIndex = userInfo["tab"] as? Int {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                    selectedTab = tabIndex
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("ShowPaywall"))) { notification in
            // Feature gates post this without a source; the win-back
            // notification posts `source = winback` so the two funnels stay
            // separable. A premium user never gets a paywall from here.
            let source = (notification.userInfo?["source"] as? String)
                .flatMap(Analytics.PaywallSource.init(rawValue:)) ?? .featureGate
            guard !isPremiumUser else { return }

            paywallSource = source
            paywallGate = (notification.userInfo?["gate"] as? String).flatMap(PremiumGate.init(rawValue:))
            showPaywall = true
        }
        .onChange(of: subscriptionManager.isSubscribed) { _, _ in
            // Entitlement resolved (or lapsed) — reconcile the T-60 win-back so
            // a paying user never gets it and a lapsed one gets it back.
            syncWinBackNotification()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("ShowFeedback"))) { _ in
            feedbackManager.requestFeedback()
        }
    }
}

struct LuxuryHeader: View {
    @EnvironmentObject var dataManager: DataManager
    @State private var showSettings = LuxuryHeader.opensSettingsOnLaunch

    /// `-debugOpenSettings YES` (debug builds only).
    private static var opensSettingsOnLaunch: Bool {
        #if DEBUG
        return UserDefaults.standard.bool(forKey: "debugOpenSettings")
        #else
        return false
        #endif
    }

    var body: some View {
        HStack(spacing: 0) {
            // Title + wedding date. (This used to lead with a clock, which only
            // repeated the status bar.)
            VStack(alignment: .leading, spacing: 4) {
                Text("YOUR WEDDING")
                    .font(.system(size: 13, weight: .regular, design: .serif))
                    .letterSpacing(3)
                    .foregroundColor(Color(hex: "2C2C2C"))

                if let wedding = dataManager.wedding {
                    Text(wedding.date, format: .dateTime.day().month(.abbreviated).year())
                        .font(.system(size: 12, weight: .regular, design: .rounded))
                        .foregroundColor(Color(hex: "6B6B6B"))
                        .letterSpacing(0.5)
                }
            }
            .accessibilityElement(children: .combine)

            Spacer(minLength: 12)

            // Feedback entry point
            headerButton(systemName: "bubble.left", label: "Send Feedback") {
                NotificationCenter.default.post(
                    name: NSNotification.Name("ShowFeedback"),
                    object: nil
                )
            }

            // Settings: wedding details, budget, currency.
            headerButton(systemName: "gearshape", label: "Settings") {
                showSettings = true
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
            }
        }
        .padding(.bottom, 10)
    }

    /// A quiet icon with a full 44pt target. The glyphs were 13pt, thin and
    /// light grey with no padding: hard to see and harder to hit.
    private func headerButton(systemName: String, label: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 17, weight: .light))
                .foregroundColor(Color(hex: "6B6B6B"))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(Text(label))
    }
}

struct LuxuryNavigation: View {
    @Binding var selectedTab: Int
    @Namespace private var namespace

    private let items: [(title: String, icon: String)] = [
        ("HOME", "house"),
        ("TIME", "checklist"),
        ("TEAM", "person.2"),
        ("GUESTS", "person.3"),
        ("FUNDS", "creditcard")
    ]  // Temporarily removed VISION

    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<items.count, id: \.self) { index in
                LuxuryNavItem(
                    title: LocalizedStringKey(items[index].title),
                    icon: items[index].icon,
                    isSelected: selectedTab == index,
                    namespace: namespace,
                    action: {
                        withAnimation(.easeInOut(duration: 0.4)) {
                            selectedTab = index
                        }
                    }
                )
            }
        }
        .padding(.horizontal, 8)
        .padding(.top, 8)
        .padding(.bottom, 2)
        .frame(maxWidth: .infinity)
        .background(
            // Runs under the home indicator, so the bar no longer floats above
            // a strip of page background.
            Rectangle()
                .fill(Color.white)
                .shadow(color: Color.black.opacity(0.05), radius: 12, y: -6)
                .ignoresSafeArea(edges: .bottom)
        )
    }
}

struct LuxuryNavItem: View {
    let title: LocalizedStringKey
    let icon: String
    let isSelected: Bool
    let namespace: Namespace.ID
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: isSelected ? .regular : .light))
                    .frame(height: 22)

                Text(title)
                    .font(.system(size: 10, weight: isSelected ? .semibold : .regular, design: .serif))
                    .letterSpacing(1.2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                // Thin indicator
                Rectangle()
                    .fill(Color(hex: "2C2C2C"))
                    .frame(width: 20, height: 1)
                    .opacity(isSelected ? 1 : 0)
                    .animation(.easeInOut(duration: 0.3), value: isSelected)
            }
            // Unselected labels were 9pt thin in #C4C4C4 (1.7:1 on white).
            .foregroundColor(isSelected ? Color(hex: "2C2C2C") : Color(hex: "6B6B6B"))
            // Each tab takes a fifth of the bar and is tappable edge to edge.
            .frame(maxWidth: .infinity, minHeight: 50)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

#Preview {
    ContentView()
        .environmentObject(SubscriptionManager.shared)
        .modelContainer(for: [Wedding.self, Vendor.self, Guest.self, WeddingTask.self, BudgetItem.self, Transaction.self, PlusOne.self, VendorPayment.self, VendorCommunication.self])
}