//
//  OngoingSessionOverviewSheet.swift
//  Cue
//
//  Created by Krishna Venkatramani on 19/08/2026.
//

import VanorUI
import SwiftUI
import Model
import FamilyControls
internal import AlarmKit

@Observable
@MainActor
fileprivate class OngoingSessionOverviewSheetModel: ScrollViewPhaseTracker {

    let factor: CGFloat = .totalHeight * 0.35

    enum Presentation: Int, Identifiable {
        case appSheild = 0
        
        var id: Int {
            rawValue
        }
    }
    
    var selectedPresentationDetent: PresentationDetent = .medium
    var presentation: Presentation? = nil
    var alertError: AlertError? = nil
    var completedTasks: Set<ReminderTaskModel> = .init()
    var isSaving: Bool = false
    var headerSize: CGSize = .zero
    var phaseFactor: CGFloat = 0
    @ObservationIgnored
    var canStartTracking: Bool = false
    @ObservationIgnored
    var totalChange: CGFloat = 0
    @ObservationIgnored
    var saveTask: ((ReminderTaskModel) -> Void)?
    
    func saveTasks() async {
        let completedTasks = self.completedTasks
        isSaving = true
        await withDiscardingTaskGroup { [weak self] group in
            for completedTask in completedTasks {
                group.addTask { @MainActor in
                    self?.saveTask?(completedTask)
                }
            }
        }
        isSaving = false
    }
    
    func updateCompletedTask(_ sessionTask: ReminderTaskModel) {
        if completedTasks.contains(sessionTask) {
            completedTasks.remove(sessionTask)
        } else {
            completedTasks.insert(sessionTask)
        }
    }
    
    func sessionRowModel(_ sessionTask: ReminderTaskModel) -> ReminderTaskView.Model {
        let callback: Callback = { [weak self] in
            self?.updateCompletedTask(sessionTask)
        }
        
        return .init(taskTitle: sessionTask.title,
                     icon: .init(sessionTask.icon)!,
                     viewType: .checklist(completedTasks.contains(sessionTask), callback),
                     action: callback)
    }
    
    var largestDetent: PresentationDetent { .large }
    
    func presentAppSheild() {
        Task { @MainActor in
            do {
                switch try await CueAppBlockManager.retrieveAuthorization() {
                case .notDetermined:
                    break
                case .denied:
                    self.alertError = .deniedAppBlock
                case .approved, .approvedWithDataAccess:
                    self.presentation = .appSheild
                @unknown default:
                    self.alertError = .unknown
                }
            } catch let appBlockError as CueAppBlockManager.Error {
                switch appBlockError {
                case .deniedAccess:
                    self.alertError = .deniedAppBlock
                case .unknownStatus:
                    self.alertError = .unknown
                }
            } catch {
                self.alertError = .unknown
            }
        }
    }
    
    func presentAlarm(_ completion: @escaping Callback) {
        Task { @MainActor in
            do {
                switch try await CueAlarmManager.checkAuthorizationStatus() {
                case .notDetermined:
                    break
                case .denied:
                    self.alertError = .deniedAlarm
                case .authorized:
                    completion()
                @unknown default:
                    self.alertError = .unknown
                }
            } catch {
                self.alertError = .unknown
            }
        }
    }
}

struct OngoingSessionOverviewSheet: View {

    enum ViewType {
        case sheet
        case view
    }
    
    let factor: CGFloat = .totalHeight * 0.35
    @Environment(FocusSessionCoordinator.self) var coordinator
    @Environment(Store.self) var store
    @Environment(\.dismiss) var dismiss
    @Environment(\.theme) var theme
    let viewType: ViewType
    
    init(viewType: ViewType) {
        self.viewType = viewType
    }
    
    @State private var viewModel: OngoingSessionOverviewSheetModel = .init()

    var sessionTasks: [ReminderTaskModel] {
        coordinator.reminderTasks
    }
    
    var name: String {
        coordinator.sessionAttributes?.name ?? "N/A"
    }
    
    var sessionType: FocusSessionType {
        switch coordinator.selectedTimerType {
        case .classic:
            return .classic
        case .pomodoro:
            return .pomodoro(currentIndex: coordinator.currentSessionIndex, total: coordinator.pomodoroSessionCount)
        }
    }
    
    var icon: Icon {
        coordinator.sessionAttributes?.icon ?? .unavailableIcon
    }
    
    var timeIntervalRange: ClosedRange<Date> {
        guard let session = coordinator.session else {
            dismiss()
            return .init(uncheckedBounds: (Date.now.startOfDay, Date.now.endOfDay))
        }
        
        switch coordinator.selectedTimerType {
        case .classic:
            guard let startDate = session.startTime, let endDate = session.endTime else {
                fatalError("Session's can't have nil startTime and endTime")
            }
            return startDate...endDate
        case .pomodoro:
            guard let pomodoroSession = session as? PomodoroFocusSession,
                  let startDate = pomodoroSession.currentSession.startTime,
                  let endDate = pomodoroSession.currentSession.endTime
            else {
                fatalError("Session's can't have nil startTime and endTime")
            }
            
            return startDate...endDate
        }
    }
    
    var presentedAsASheet: Bool {
        switch viewType {
        case .sheet:
            return true
        case .view:
            return false
        }
    }
    
    var contentTopMargin: CGFloat {
        guard presentedAsASheet else { return 0 }
        return viewModel.headerSize.height * (1 - viewModel.phaseFactor) * -1
    }
    
    var sessionActions: [SessionOverviewHeaderView.AccessoryAction] {
        let alarmAction = SessionOverviewHeaderView.AccessoryAction.alarm(timeIntervalRange.upperBound, coordinator.isAlarmOn) { turnOn in
            if turnOn {
                viewModel.presentAlarm {
                    coordinator.setupAlarmForOngoingSesion()
                }
            } else {
                coordinator.cancelScheduledAlarm()
            }
        }
        
        let applicationSheild = SessionOverviewHeaderView.AccessoryAction.appSheild(coordinator.shieldActivities, coordinator.appShieldIsOn) { turnOn in
            if turnOn {
                viewModel.presentAppSheild()
            } else {
                coordinator.removeAppShield()
            }
        }
        
        return [alarmAction, applicationSheild]
    }
    
    @ViewBuilder
    var scrollViewContent: some View {
        if !sessionTasks.isEmpty {
            LazyVStack(alignment: .leading, spacing: 0) {
                Section {
                    VStack(spacing: 4) {
                        ForEach(sessionTasks) { sessionTask in
                            ReminderTaskView(model: viewModel.sessionRowModel(sessionTask))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .modifier(RowBackground())
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 24))
                } header: {
                    Text("Subtasks")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(theme.foregroundSecondary)
                        .padding(.bottom, 16)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 16)
        } else {
            ContentUnavailableView("No tasks to track in this session", systemSymbol: .checkmarkCircle, description: nil)
                .frame(maxHeight: .infinity, alignment: .center)
        }
    }
    
    @ViewBuilder
    private var content: some View {
        switch viewType {
        case .sheet:
            NavigationView {
                ZStack(alignment: .top) {
                    Color.cueItBackground
                        .ignoresSafeArea(edges: .vertical)
                        .opacity(presentedAsASheet ? viewModel.phaseFactor : 1)
                    
                    ScrollView {
                        scrollViewContent
                            .offset(x: 0, y: contentTopMargin)
                    }
                }
                .navigationTitle("Session Overview")
                .navigationBarTitleDisplayMode(.inline)
                .scrollEdgeEffectHidden()
                .scrollPhaseTracker(viewModel)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button(role: .close) {
                            Task { @MainActor in
                                coordinator.completedReminderTasks = viewModel.completedTasks
                                dismiss()
                            }
                        }
                    }
                }
                .safeAreaInset(edge: .top, alignment: .center, spacing: 8) {
                    SafeTopAreaView(name: name,
                                    sessionType: sessionType,
                                    icon: icon,
                                    timeIntervalRange: timeIntervalRange,
                                    timeProgress: coordinator.progress,
                                    pauseTime: coordinator.pausedAt,
                                    actions: sessionActions,
                                    phaseFactor: viewModel.phaseFactor,
                                    headerSize: $viewModel.headerSize)
                }
                .safeAreaInset(edge: .bottom, alignment: .center, spacing: 8) {
                    SafeAreaBottomView(name: name,
                                       timeIntervalRange: timeIntervalRange,
                                       sessionType: sessionType,
                                       icon: icon,
                                       shieldActivities: coordinator.shieldActivities,
                                       phaseFactor: viewModel.phaseFactor,
                                       isAlarmOn: coordinator.isAlarmOn,
                                       isAppSheildOn: coordinator.appShieldIsOn,
                                       pauseTime: coordinator.pausedAt)
                }
            }
        case .view:
            ScrollView {
                scrollViewContent
            }
        }
    }
    
    var body: some View {
        content
        .cueAlert(alert: $viewModel.alertError)
        .sheet(item: $viewModel.presentation, onDismiss: nil) { presentation in
            switch presentation {
            case .appSheild:
                BlockAppView(selectedActivities: coordinator.shieldActivities) { activities in
                    coordinator.shieldActivities = activities
                    if !activities.isEmpty {
                        coordinator.applyAppShieldForOngoingSession()
                    } else {
                        coordinator.removeAppShield()
                    }
                }
            }
        }
        .onDisappear(perform: {
            viewModel.selectedPresentationDetent = .medium
        })
        .presentationDetents([.medium, .large], selection: $viewModel.selectedPresentationDetent)
        .onAppear {
            viewModel.completedTasks = coordinator.completedReminderTasks
        }
    }
    
    
    // MARK: - Log Reminder Tasks
    
    private func logReminderTasks() {
        viewModel.completedTasks
    }
    
    
    // MARK: - SafeTopAreaView

    struct SafeTopAreaView: View {

        let name: String?
        let sessionType: FocusSessionType
        let icon: Icon?
        let timeIntervalRange: ClosedRange<Date>
        let timeProgress: CGFloat
        let pauseTime: Date?
        let actions: [SessionOverviewHeaderView.AccessoryAction]
        let phaseFactor: CGFloat
        @Binding var headerSize: CGSize

        var body: some View {
            SessionOverviewHeaderView(name: name,
                                      sessionType: sessionType,
                                      icon: icon,
                                      timeIntervalRange: timeIntervalRange,
                                      timeProgress: timeProgress,
                                      pauseTime: pauseTime,
                                      actions: actions)
                .popIn(percent: 1 - phaseFactor)
                .padding(.vertical, 12)
                .padding(.horizontal, 24)
                .background(alignment: .bottom, content: {
                    Rectangle()
                        .fill(.cueItBackground.opacity(phaseFactor))
                        .mask(alignment: .top) {
                            LinearGradient(stops: [.init(color: Color.black, location: 0.975), .init(color: Color.clear, location: 1)], startPoint: .top, endPoint: .bottom)
                        }
                        .ignoresSafeArea(edges: .top)
                })
                .disabled(phaseFactor != 1)
                .onGeometryChange(for: CGSize.self, of: { $0.size }) { newValue in
                    headerSize = newValue
                }
                .opacity(phaseFactor)
        }
    }


    // MARK: - SafeBottomAreaView
    
    struct SafeAreaBottomView: View {
        
        let name: String
        let timeIntervalRange: ClosedRange<Date>
        let sessionType: FocusSessionType
        let icon: Icon
        let shieldActivities: FamilyActivitySelection
        let phaseFactor: CGFloat
        let isAlarmOn: Bool
        let isAppSheildOn: Bool
        let pauseTime: Date?

        var body: some View {
            VStack(alignment: .leading, spacing: 14) {
                SessionOverviewBottomEdgeView(model: .init(name: name,
                                                           viewType: .sheetOverview(timeIntervalRange),
                                                           sessionType: sessionType,
                                                           icon: icon,
                                                           pauseTime: pauseTime))
                HStack(alignment: .center, spacing: 4) {
                    SessionOverviewBottomEdgeAccesoryView(viewInfo: .alarm(timeIntervalRange.lowerBound), isActive: isAlarmOn)
                    SessionOverviewBottomEdgeAccesoryView(viewInfo: .appSheild(shieldActivities), isActive: isAppSheildOn)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.top, 24)
            .padding(.horizontal, 24)
            .fixedSize(horizontal: false, vertical: true)
            .background(alignment: .bottom, content: {
                Rectangle()
                    .fill(Material.thin)
                    .mask(alignment: .top) {
                        LinearGradient(stops: [.init(color: Color.clear, location: 0), .init(color: Color.black, location: 0.2)], startPoint: .top, endPoint: .bottom)
                    }
                    .ignoresSafeArea(edges: .bottom)
            })
            .opacity((0...0.2).normalize(for: 1 - phaseFactor))
            .animation(nil, value: phaseFactor)
        }
    }
    
}


extension ClosedRange where Self.Bound == CGFloat {
    func normalize(for value: Self.Bound) -> Self.Bound {
        let min = lowerBound as Self.Bound
        let max = upperBound as Self.Bound
        let denom = max - min
        let num = value - min
        
        return num / denom
    }
}

// MARK: - Alert

extension OngoingSessionOverviewSheetModel {
    @MainActor
    enum AlertError: Error, LocalizedError, CueAlertError {
        case deniedAppBlock
        case deniedAlarm
        case unknown
        
        var buttonTitle: String? {
            switch self {
            case .deniedAppBlock:
                return "Enable Screen Time Restrictions"
            case .deniedAlarm:
                return "Enable Alarms"
            case .unknown:
                return nil
            }
        }
        
        var actions: [CueAlertAction] {
            switch self {
            case .deniedAppBlock, .deniedAlarm:
                return [.customAction(buttonTitle!, {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }), .cancel]
            case .unknown:
                return [.ok]
            }
        }
        
        var errorDescription: String? {
            switch self {
            case .deniedAppBlock:
                return "Denied Screen Time Restrictions"
            case .deniedAlarm:
                return "Denied Alarms"
            case .unknown:
                return "Unknown Error"
            }
        }
        
        var failureReason: String? {
            switch self {
            case .deniedAppBlock:
                return "You denied access for Screen Time Restrictions"
            case .deniedAlarm:
                return "You denied access for Alarms"
            case .unknown:
                return "Something Wrong happened, Try again later."
            }
        }
        
        var recoverySuggestion: String? {
            switch self {
            case .deniedAppBlock, .deniedAlarm:
                return "Tap on '\(buttonTitle ?? "Action Below")'"
            case .unknown:
                return nil
            }
        }
    }
}
