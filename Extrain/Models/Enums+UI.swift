//
//  Enums+UI.swift
//  Extrain
//
//  SwiftUI presentation helpers kept separate so domain enums stay Foundation-only
//  and remain safe to encode/decode off the main actor (offline cache / sync queue).
//

import SwiftUI

extension SetType {
    var tint: Color {
        switch self {
        case .normal: return ExTrainTheme.textSecondary
        case .warmup: return ExTrainTheme.warning
        case .drop: return Color.cyan
        case .failure: return ExTrainTheme.danger
        }
    }
}
