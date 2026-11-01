//
//  FTVerticalSelector.swift
//  Cue
//
//  Created by Krishna Venkatramani on 19/12/2026.
//

import SwiftUI
import VanorUI
import Model

private extension FTQSVerticalSessionSelector.Item {
    init(from item: FTQuickStartViewModel.TimerType) {
        switch item {
        case .focus:
            self = .focus
        case .reminder(let reminderModel):
            self = .reminder(reminderModel)
        }
    }
    
    func convertTo() -> FTQuickStartViewModel.TimerType {
        switch self {
        case .focus:
            return .focus
        case .reminder(let reminderModel):
            return .reminder(reminderModel)
        }
    }
}

private extension Array where Self.Element == FTQuickStartViewModel.TimerType {
    func mapToItems() -> [FTQSVerticalSessionSelector.Item] {
        self.map { .init(from: $0) }
    }
}

struct FTQSVerticalSessionSelector: View {
    
    enum Item: Identifiable, Hashable {
        case focus
        case reminder(ReminderModel)
        
        var id: String {
            switch self {
            case .focus:
                return "focus"
            case .reminder(let reminderModel):
                return "reminder_\(reminderModel.notificationID.uuidString)"
            }
        }
        
        var icon: Icon {
            switch self {
            case .focus:
                return .symbol(.timer)
            case .reminder(let reminderModel):
                return .init(reminderModel.icon)!
            }
        }
        
        var theme: LCHColor {
            switch self {
            case .focus:
                return Color.proSky
            case .reminder(let reminderModel):
                return .init(color: reminderModel.color)
            }
        }
        
        var title: String {
            switch self {
            case .focus:
                return "Focus"
            case .reminder(let reminderModel):
                return reminderModel.title
            }
        }
    }
    
    @Binding var selectedItem: Item
    let items: [Item]
    
    fileprivate init(selectedItem: Binding<Item>, timerItems: [Item]) {
        self._selectedItem = selectedItem
        self.items = timerItems
    }
    
    
    init(selectedTimerItem: Binding<FTQuickStartViewModel.TimerType>, timerItems: [FTQuickStartViewModel.TimerType]) {
        self._selectedItem = .init(get: { .init(from: selectedTimerItem.wrappedValue) }, set: { selectedTimerItem.wrappedValue = $0.convertTo() })
        self.items = timerItems.mapToItems()
    }
    
    var itemSize: CGSize {
        FocusReminderCarouselSelectorView.itemSize
    }

    /// Bridges the ScrollView's scroll position (keyed by `TimerType.ID`)
    /// to the non-optional `selectedTimerItem` on the view model.
    private var scrolledItemID: Binding<Item.ID?> {
        Binding(
            get: { selectedItem.id },
            set: { newID in
                guard let newID,
                      let item = items.first(where: { $0.id == newID }),
                      item != selectedItem
                else { return }
                selectedItem = item
            }
        )
    }

    
    var body: some View {
        ScrollView(.vertical) {
            LazyVStack(alignment: .center, spacing: 0) {
                ForEach(items) { item in
                    SessionPreviewCard(item: item)
                        .containerRelativeFrame(.vertical)
                }
            }
            .scrollTargetLayout()
            .padding(.horizontal, 2)
        }
        .scrollPosition(id: scrolledItemID, anchor: .center)
        .scrollTargetBehavior(.viewAligned(limitBehavior: .alwaysByOne))
        .scrollIndicators(.hidden)
        .scrollEdgeEffectStyle(.soft, for: .vertical)
    }

    
    // MARK: - Session Preview Card
    
    struct SessionPreviewCard: View {
        let item: Item
        
        func taskModel(_ task: ReminderTaskModel) -> ReminderTaskView.Model {
            .init(taskTitle: task.title, icon: .init(task.icon) ?? .symbol(.questionmark), viewType: .display(item.theme))
        }
        
        var body: some View {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .center, spacing: 8) {
                    ReminderIconView(icon: item.icon,
                                     foregroundColor: item.theme.foregroundPrimary,
                                     backgroundColor: item.theme.backgroundSecondary,
                                     font: .footnote)
                        .frame(width: 32, height: 32, alignment: .center)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.title)
                            .font(.headline)
                        if case .reminder(let reminderModel) = item, !reminderModel.tasks.isEmpty {
                            Text("\(reminderModel.tasks.count) SUBTASKS")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(item.theme.foregroundSecondary)
                        }
                    }
                }
                
                switch item {
                case .focus:
                    ContentUnavailableView("Add Subtasks", systemSymbol: .plusCircleFill, description: Text("Add subtasks you'd like to track during Focus Session").font(.subheadline).foregroundStyle(item.theme.foregroundSecondary))
                        .foregroundStyle(item.theme.foregroundTertiary)
                case .reminder(let reminderModel):
                    if reminderModel.tasks.isEmpty {
                        ContentUnavailableView("Add Subtasks", systemSymbol: .plusCircleFill, description: Text("Add subtasks you'd like to track during Focus Session").font(.subheadline).foregroundStyle(item.theme.foregroundSecondary))
                            .foregroundStyle(item.theme.foregroundTertiary)
                    } else {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(reminderModel.tasks) { task in
                                ReminderTaskView(model: taskModel(task))
                            }
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 24))
                        .frame(maxHeight: .infinity, alignment: .top)
                    }
                }
            }
            .padding(.init(top: 18, leading: 18, bottom: 18, trailing: 18))
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .glassEffect(.clear.tint(item.theme.surfaceSecondary), in: .roundedRect(cornerRadius: 32))
            .padding(.vertical, 16)
        }
    }
}

// MARK: - Session Icon Rail

/// Vertical icon carousel shown on the trailing edge of the dual (landscape) layout,
/// in the column where the trailing toolbar items would normally sit.
struct FTQSSessionIconRail: View {
    typealias Item = FTQSVerticalSessionSelector.Item

    let selectedItem: Item
    let items: [Item]

    init(selectedTimerItem: FTQuickStartViewModel.TimerType, timerItems: [FTQuickStartViewModel.TimerType]) {
        self.selectedItem = .init(from: selectedTimerItem)
        self.items = timerItems.mapToItems()
    }

    private var itemSize: CGSize {
        FocusReminderCarouselSelectorView.itemSize
    }

    var body: some View {
        CentralizeItemCarousel(selectedItem: selectedItem, orientation: .vertical, itemSize: itemSize, items: items) { item in
            ReminderIconView(icon: item.icon,
                             foregroundColor: .primary,
                             backgroundColor: item.theme.surfaceSecondary,
                             shape: .capsule,
                             font: .largeTitle)
            .overlay(alignment: .center) {
                if selectedItem == item {
                    Canvas { graphics, size in
                        graphics.drawLayer { context in
                            let path = Path.verticalCapsule(size: size).strokedPath(.init(lineWidth: 2))
                            context.fill(path, with: .color(item.theme.outlineTertiary))
                        }
                    }
                }
            }
            .padding(.all, 4)
            .frame(width: itemSize.width, height: itemSize.height, alignment: .center)
        }
        .fixedSize(horizontal: true, vertical: false)
        .disabled(true)
        .scrollIndicators(.hidden)
        .mask(alignment: .center) {
            LinearGradient(stops: [.init(color: Color.black.opacity(0), location: 0), .init(color: .black, location: 0.25), .init(color: Color.black, location: 0.75), .init(color: Color.black.opacity(0), location: 1)], startPoint: .top, endPoint: .bottom)
        }
    }
}
