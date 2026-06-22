//
//  LayoutFallback.swift
//  Extrain
//
//  Width used only as a transient fallback before a real measurement is
//  available (GeometryReader / a UIViewRepresentable's size proposal). Reads the
//  active key window instead of the deprecated, multi-window-unsafe
//  `UIScreen.main`, and is corrected on the next layout pass.
//

import UIKit

enum LayoutFallback {

    /// Best-effort current key-window width, or a sensible default if no window
    /// is attached yet. Only hit on the first frame / when a size proposal is nil.
    static var contentWidth: CGFloat {
        let width = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)?
            .bounds.width
        return width ?? 393
    }
}
