//
//  FocusReminderCarouselSelectorView.swift
//  Cue
//
//  Created by Krishna Venkatramani on 31/05/2026.
//

import SwiftUI
import VanorUI
import Model

extension ReminderModel: Identifiable {
    public var id: String {
        title
    }
}

struct FocusReminderCarouselSelectorView: View {
    
    static let itemSize: CGSize = .init(width: 72, height: 72)
    let selectedItem: FTQuickStartViewModel.TimerType?
    let items: [FTQuickStartViewModel.TimerType]
    @State private var scrollContainerSize: CGSize = .zero
    
    var body: some View {
        CentralizeItemCarousel(selectedItem: selectedItem, itemSize: Self.itemSize, items: items) { item in
            itemBubbleBuilder(icon: item.icon, theme: item.theme, selected: selectedItem == item)
        }
        .frame(height: Self.itemSize.height)
        .scrollIndicators(.hidden)
    }
    
    @ViewBuilder
    private func itemBubbleBuilder(icon: Icon, theme: LCHColor, selected: Bool) -> some View {
        let backgroundColor: Color = theme.surfaceSecondary
        ReminderIconView(icon: icon,
                         foregroundColor: .primary,
                         backgroundColor: backgroundColor,
                         shape: .capsule,
                         font: .largeTitle)
        .overlay(alignment: .center) {
            if selected {
                Canvas { graphics, size in
                    graphics.drawLayer { context in
                        let path = Path.verticalCapsule(size: size).strokedPath(.init(lineWidth: 2))
                        context.fill(path, with: .color(theme.outlineTertiary))
                    }
                }
                .frame(width: Self.itemSize.width, height: Self.itemSize.height)
            }
        }
        .padding(.all, 4)
        .frame(width: Self.itemSize.width, height: Self.itemSize.height, alignment: .center)
    }
}


fileprivate struct TestView: View {
    @State var selectedItem: FTQuickStartViewModel.TimerType?
    @State var show: Bool = true
    
    
    var body: some View {
        ZStack {
            if show {
                FocusReminderCarouselSelectorView(selectedItem: selectedItem, items: [.exampleOne(), .exampleTwo(), .exampleThree(), .exampleFour()].map { .reminder($0) })
                    .border(Color.red, width: 2)
                    .task { @MainActor in
                        selectedItem = .reminder(.exampleFour())
                        try? await Task.sleep(for: .seconds(3))
                        selectedItem = .reminder(.exampleOne())
                        try? await Task.sleep(for: .seconds(1))
                        show = false
                    }
            } else {
                Color.clear
                    .task {
                        try? await Task.sleep(for: .seconds(1))
                        show = true
                    }
            }
        }
        .animation(.easeInOut, value: selectedItem)
        .animation(.snappy, value: show)
    }
}

#Preview {
    TestView()
}
