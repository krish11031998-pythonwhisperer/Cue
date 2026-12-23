//
//  FTQuickStartView.swift
//  Cue
//
//  Created by Krishna Venkatramani on 01/06/2026.
//

import SwiftUI
import VanorUI
import Model
import FamilyControls

extension FamilyActivitySelection {
    var isEmpty: Bool {
        self.applications.isEmpty && self.categories.isEmpty && self.webDomains.isEmpty
    }
}

struct FocusCountdownTopGradient: Shape {
    nonisolated func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: .init(x: rect.minX, y: rect.minY))
            path.addLine(to: .init(x: rect.maxX, y: rect.minY))
            path.addQuadCurve(to: .init(x: rect.minX, y: rect.minY), control: .init(x: rect.midX, y: rect.maxY * 0.45))
        }
    }
}

struct FTQuickStartView: View {

    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    @Environment(\.verticalSizeClass) var verticalSizeClass
    @Environment(\.dismiss) var dismiss
    @Bindable private var coordinator: FocusSessionCoordinator
    @State private var viewModel: FTQuickStartViewModel = .init()
    @State private var isLandscape: Bool = false
    let reminders: [ReminderModel]
    @Environment(\.colorScheme) var colorScheme
    
    init(coordinator: FocusSessionCoordinator, reminders: [ReminderModel]) {
        self.coordinator = coordinator
        self.reminders = reminders
    }
    
    var appTheme: LCHColor {
        Color.proSky
    }
    
    private func radialGradient(width: CGFloat) -> RadialGradient {
        switch colorScheme {
        case .light:
            RadialGradient(colors: [appTheme.baseColor.opacity(0.5), appTheme.baseColor.opacity(0.3), appTheme.baseColor.opacity(0.1), appTheme.baseColor.opacity(0)], center: .center, startRadius: 0, endRadius: width)
        case .dark:
            RadialGradient(colors: [appTheme.baseColor.opacity(1), appTheme.baseColor.opacity(0.5), appTheme.baseColor.opacity(0.2), appTheme.baseColor.opacity(0)], center: .center, startRadius: 0, endRadius: width)
        @unknown default:
            RadialGradient(colors: [appTheme.baseColor.opacity(0.5), appTheme.baseColor.opacity(0.3), appTheme.baseColor.opacity(0.1), appTheme.baseColor.opacity(0)], center: .center, startRadius: 0, endRadius: width)
        }
    }
    
    private var defaultColor: Color {
        switch colorScheme {
        case .light:
            Color.waveformColorOne
        case .dark:
            Color.waveformDarkColorOne
        @unknown default:
            Color.waveformColorOne
        }
    }
    
    private var gestureRecognizerEnabled: Bool {
        coordinator.state == .idle || coordinator.state == .reset
    }
    
    private var linearGradientBackground: some View {
        let mainColor: LCHColor
        switch viewModel.selectedTimerItem {
        case .focus:
            mainColor = .init(color: defaultColor)
        case .reminder(let reminderModel):
            mainColor = .init(color: reminderModel.color)
        }
        
        return LinearGradient(stops: [
            .init(color: mainColor.backgroundPrimary, location: 0),
            .init(color: mainColor.backgroundPrimary.opacity(0.6), location: 0.1),
            .init(color: mainColor.backgroundPrimary.opacity(0.3), location: 0.2),
            .init(color: mainColor.backgroundPrimary.opacity(0.1), location: 0.5)],
                       startPoint: .top,
                       endPoint: .bottom)
    }
    
    var `dualLayout`: Bool {
        switch horizontalSizeClass {
        case .compact:
            return false
        case .regular:
            switch verticalSizeClass {
            case .compact:
                return true
            case .regular:
                return isPhone ? isLandscape : false
            @unknown default:
                return true
            }
        @unknown default:
            return false
        }
    }

    private var isPhone: Bool {
        UIDevice.current.userInterfaceIdiom == .phone
    }

    var body: some View {
        Group {
            if !dualLayout {
                FTSessionView(coordinator: coordinator, viewType: .quickStart(delay: 0.4)) {
                    FTCountdownContainerWithCarousel(showsCarousel: true)
                }
                .gesture(DragPopGesture(isEnabled: gestureRecognizerEnabled, translation: dragGestureHandler, hasEnded: hasEnded))
            } else {
                HStack(alignment: .center, spacing: 0) {
                    FTCountdownContainerWithCarousel(showsCarousel: false)
                        .frame(maxWidth: .infinity)
                    
                    FTSessionView(coordinator: coordinator, viewType: .quickStart(delay: 0.4)) {
                        ZStack(alignment: .center) {
                            Color.cueItBackground
                                .ignoresSafeArea()
                            if coordinator.session == nil {
                                FTQSVerticalSessionSelector(selectedTimerItem: $viewModel.selectedTimerItem, timerItems: viewModel.timerItems)
                                    .transition(.blurReplace)
                            } else {
                                OngoingSessionOverviewSheet(viewType: .view)
                                    .transition(.blurReplace)
                            }
                        }
                        .toolbarVisibility(.hidden, for: .navigationBar)
                        .animation(.easeInOut, value: coordinator.session == nil)
                    }
                    .frame(maxWidth: .infinity)
        
                    FTQSSessionIconRail(selectedTimerItem: viewModel.selectedTimerItem, timerItems: viewModel.timerItems)
                        .padding(.horizontal, 8)
                        .frame(maxHeight: .infinity)
                }
                .ignoresSafeArea(.all, edges: .trailing)
                .background(alignment: .center) {
                    Color.cueItBackground.ignoresSafeArea(.all, edges: .all)
                }
                .overlay(alignment: .topLeading) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemSymbol: .chevronDown)
                            .font(.headline)
                            .frame(width: 44, height: 44)
                            .glassEffect(.clear.interactive(), in: .circle)
                    }
                    .buttonStyle(.plain)
                    .buttonBorderShape(.circle)
                    .padding(.leading, 16)
                    .padding(.top, 16)
                }
                .animation(.snappy(duration: 0.3), value: coordinator.session == nil)
            }
        }
        .sensoryFeedback(.selection, trigger: viewModel.selectedTimerItem)
        .onGeometryChange(for: Bool.self, of: { $0.size.width > $0.size.height }) { newValue in
            isLandscape = newValue
        }
        .environment(viewModel)
        .environment(coordinator)
        .onChange(of: viewModel.selectedTimerItem, initial: true) { _, newValue in
            coordinator.reminderModel = viewModel.selectedReminder()
            coordinator.sessionAttributes = viewModel.focusSessionAttributes()
            coordinator.shieldConfiguration = viewModel.appShieldConfiguration()
        }
        .onChange(of: reminders, initial: true) { oldValue, newValue in
            viewModel.updateWithReminders(newValue)
        }
        .environment(\.theme, viewModel.selectedTimerItem.theme)
    }
    
    private func dragGestureHandler(_ point: CGPoint) {
        let x = point.x
        guard abs(x) > 0 else {
            withAnimation(.snappy) {
                viewModel.panGestureTranslation = 0
            }
            return
        }
        let diff = min(1, max(0, abs(x)/FTQuickStartViewModel.translationsXThreshold))
        viewModel.panGestureTranslation = diff
    }
    
    private func hasEnded(_ point: CGPoint) {
        let x = point.x
        guard abs(x) > FTQuickStartViewModel.translationsXThreshold else {
            withAnimation(.snappy) {
                self.viewModel.panGestureTranslation = 0
            }
            return
        }
        viewModel.updateSelectedReminder(forwards: x < 0, backwards: x > 0)
    }
    
    // MARK: Main Content
    
    struct FTCountdownContainerWithCarousel: View {
        @Environment(FocusSessionCoordinator.self) var coordinator
        @Environment(FTQuickStartViewModel.self) var viewModel
        let showsCarousel: Bool

        var body: some View {
            ZStack(alignment: .center) {
                Color.cueItBackground
                    .ignoresSafeArea(edges: .all)
                
                FocusCountdownTimerView()
                    .padding(.horizontal, 8)
            }
            .safeAreaBar(edge: .top, alignment: .center, spacing: 8) {
                TopCarouselView(isVisible: showsCarousel,
                                session: coordinator.session,
                                selectedTimerItem: viewModel.selectedTimerItem,
                                timerItems: viewModel.timerItems)
            }
            .animation(.snappy(duration: 0.3), value: coordinator.session == nil)
        }
        
    }
    
    // MARK: - Top Carousel View
    
    struct TopCarouselView: View {
        let isVisible: Bool
        let session: FocusSession?
        let selectedTimerItem: FTQuickStartViewModel.TimerType
        let timerItems: [FTQuickStartViewModel.TimerType]

        var body: some View {
            if session == nil && isVisible {
                FocusReminderCarouselSelectorView(selectedItem: selectedTimerItem, items: timerItems)
                    .fixedSize(horizontal: false, vertical: true)
                    .disabled(true)
                    .transition(.popIn.combined(with: .opacity))
            } else {
                EmptyView()
            }
        }
    }
}

#Preview {
    @Previewable @State var coordinator: FocusSessionCoordinator = .init(alarmCoordinator: nil, liveActivityCoordinator: nil, appShieldCoordinator: nil, storeCoordinator: nil)
    // NOTE: the launch control is already rendered by FTQuickStartView's own bottom
    // footer (FloatingFocusTimerFooterView), so the previous `.safeAreaBar` overlay
    // here was a duplicate and has been removed.
    FTQuickStartView(coordinator: coordinator, reminders: [.exampleOne(), .exampleTwo(), .exampleThree(), .exampleFour()])
        .environment(SubscriptionManager())
        .environment(Store())
        .frame(maxWidth: .infinity, alignment: .center)
}
