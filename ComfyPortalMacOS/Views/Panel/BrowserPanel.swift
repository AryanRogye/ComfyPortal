//
//  BrowserPanel.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/16/26.
//

import SwiftUI

struct BrowserPanel: View {

    let target: WebViewModel
    let width: CGFloat
    let onClickOption: (PanelOptions) -> Void

    var iconColor: Color {
        return target.iconColor ?? .black
    }

    var backgroundColor: Color? {
        if let nsColor = target.dominantColorInPage {
            return Color(nsColor: nsColor)
        }
        return nil
    }

    var body: some View {
        HStack(spacing: 0) {
            Rectangle()
                .fill(.gray.opacity(0.3))
                .frame(width: 1)
                .frame(maxHeight: .infinity)
            VStack {
                ForEach(PanelOptions.allCases, id: \.self) { option in
                    BrowserPanelButton(iconColor: iconColor, background: backgroundColor, image: option.symbol) {
                        onClickOption(option)
                    }
                }
            }
            .frame(width: width)
            .frame(maxHeight: .infinity, alignment: .top)
        }
        .background {
            if let backgroundColor {
                backgroundColor
            } else {
                VisualEffectView()
            }
        }
    }
}

#Preview {
    BrowserPanel(
        target: .init(services: WebViewModelServices(
            networkFilteringService: NetworkFilteringService(),
            popupFilteringService: PopupFilteringService(),
            searchCoordinator: SearchCoordinator()
        )),
        width: 50
    ) { option in
    }
}
