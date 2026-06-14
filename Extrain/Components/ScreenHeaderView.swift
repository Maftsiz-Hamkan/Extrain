//
//  ScreenHeaderView.swift
//  Extrain
//

import SwiftUI

struct ScreenHeaderView<Trailing: View>: View {
    var title: String
    var subtitle: String?
    @ViewBuilder var trailing: () -> Trailing

    init(title: String, subtitle: String? = nil, @ViewBuilder trailing: @escaping () -> Trailing) {
        self.title = title
        self.subtitle = subtitle
        self.trailing = trailing
    }

    var body: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 2) {
                if let subtitle {
                    Text(subtitle.uppercased())
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ExTrainTheme.accent)
                }
                Text(title)
                    .font(.largeTitle.weight(.bold))
                    .foregroundStyle(ExTrainTheme.textPrimary)
            }
            Spacer()
            trailing()
        }
    }
}

extension ScreenHeaderView where Trailing == EmptyView {
    init(title: String, subtitle: String? = nil) {
        self.init(title: title, subtitle: subtitle, trailing: { EmptyView() })
    }
}
