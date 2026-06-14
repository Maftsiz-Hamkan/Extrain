//
//  SwipeToDelete.swift
//  Extrain
//
//  UIKit-driven swipe row for smooth ProMotion tracking inside ScrollViews.
//  Applies a direct CGAffineTransform to hosted SwiftUI content (no per-frame
//  SwiftUI state updates).
//

import SwiftUI
import UIKit

enum SwipeToDeleteHandle: Equatable {
    case trailingFullRow
    case trailingHandle(width: CGFloat)
    case leading(width: CGFloat)
}

struct SwipeToDelete<Content: View>: View {
    var onDelete: () -> Void
    var handle: SwipeToDeleteHandle = .trailingFullRow
    var onTap: (() -> Void)? = nil
    @ViewBuilder var content: Content

    var body: some View {
        SwipeToDeleteRepresentable(
            onDelete: onDelete,
            handle: handle,
            onTap: onTap,
            content: content
        )
        .frame(maxWidth: .infinity)
        .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Representable

private struct SwipeToDeleteRepresentable<Content: View>: UIViewRepresentable {
    var onDelete: () -> Void
    var handle: SwipeToDeleteHandle
    var onTap: (() -> Void)?
    var content: Content

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> SwipeRowUIView {
        let row = SwipeRowUIView()
        row.onDelete = { onDelete() }
        row.onTap = onTap
        row.setHandle(handle)

        let hosting = UIHostingController(rootView: content)
        hosting.view.backgroundColor = .clear
        hosting.safeAreaRegions = []
        context.coordinator.hosting = hosting
        row.setContentView(hosting.view)

        return row
    }

    func updateUIView(_ row: SwipeRowUIView, context: Context) {
        row.onDelete = { onDelete() }
        row.onTap = onTap
        row.setHandle(handle)
        row.updateInteractionCallbacks()
        context.coordinator.hosting?.rootView = content
        row.setNeedsLayout()
        row.invalidateIntrinsicContentSize()
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: SwipeRowUIView, context: Context) -> CGSize? {
        let width = proposal.width ?? UIScreen.main.bounds.width - (ExTrainTheme.screenPadding * 2)
        let height = uiView.fittingHeight(for: width)
        return CGSize(width: width, height: height)
    }

    final class Coordinator {
        var hosting: UIHostingController<Content>?
    }
}

// MARK: - UIKit row

private enum SwipeRowHandleMode: Equatable {
    case trailingFullRow
    case trailingStrip(width: CGFloat)
    case leadingStrip(width: CGFloat)
}

private final class SwipeRowUIView: UIView, UIGestureRecognizerDelegate {
    var onDelete: (() -> Void)?
    var onTap: (() -> Void)?

    private let actionWidth: CGFloat = 76

    private let deleteBackground = UIView()
    private let deleteButton = UIButton(type: .system)
    private let contentContainer = UIView()

    private var contentView: UIView?
    private var deleteBackgroundLeading: NSLayoutConstraint?
    private var deleteBackgroundTrailing: NSLayoutConstraint?
    private var deleteBackgroundWidth: NSLayoutConstraint?
    private var deleteButtonLeading: NSLayoutConstraint?
    private var deleteButtonTrailing: NSLayoutConstraint?

    private var handleMode: SwipeRowHandleMode = .trailingFullRow
    private var isLeading = false
    private var isOpen = false
    private var panStartOffset: CGFloat = 0
    private var currentOffset: CGFloat = 0

    private var usesHandleStrip: Bool {
        switch handleMode {
        case .trailingFullRow: return false
        case .trailingStrip, .leadingStrip: return true
        }
    }

    private lazy var panGesture: UIPanGestureRecognizer = {
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        pan.delegate = self
        return pan
    }()

    private lazy var tapGesture: UITapGestureRecognizer = {
        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap))
        tap.delegate = self
        return tap
    }()

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    func setHandle(_ handle: SwipeToDeleteHandle) {
        switch handle {
        case .trailingFullRow:
            handleMode = .trailingFullRow
            isLeading = false
        case .trailingHandle(let width):
            handleMode = .trailingStrip(width: width)
            isLeading = false
        case .leading(let width):
            handleMode = .leadingStrip(width: width)
            isLeading = true
        }
        updateDeleteSideConstraints()
        updateTapEnabled()
    }

    func setContentView(_ view: UIView) {
        contentView?.removeFromSuperview()
        contentView = view
        view.translatesAutoresizingMaskIntoConstraints = false
        contentContainer.addSubview(view)
        NSLayoutConstraint.activate([
            view.leadingAnchor.constraint(equalTo: contentContainer.leadingAnchor),
            view.trailingAnchor.constraint(equalTo: contentContainer.trailingAnchor),
            view.topAnchor.constraint(equalTo: contentContainer.topAnchor),
            view.bottomAnchor.constraint(equalTo: contentContainer.bottomAnchor),
        ])
        invalidateIntrinsicContentSize()
    }

    private func setup() {
        clipsToBounds = true
        backgroundColor = .clear

        deleteBackground.backgroundColor = UIColor(red: 0.95, green: 0.35, blue: 0.35, alpha: 1)
        deleteBackground.translatesAutoresizingMaskIntoConstraints = false
        deleteBackground.isHidden = true
        addSubview(deleteBackground)

        var config = UIButton.Configuration.plain()
        config.image = UIImage(systemName: "trash.fill")
        config.baseForegroundColor = .white
        deleteButton.configuration = config
        deleteButton.translatesAutoresizingMaskIntoConstraints = false
        deleteButton.isHidden = true
        deleteButton.addTarget(self, action: #selector(handleDeleteTap), for: .touchUpInside)
        addSubview(deleteButton)

        contentContainer.backgroundColor = .clear
        contentContainer.translatesAutoresizingMaskIntoConstraints = false
        addSubview(contentContainer)

        deleteBackgroundLeading = deleteBackground.leadingAnchor.constraint(equalTo: leadingAnchor)
        deleteBackgroundTrailing = deleteBackground.trailingAnchor.constraint(equalTo: trailingAnchor)
        deleteBackgroundWidth = deleteBackground.widthAnchor.constraint(equalToConstant: 0)
        deleteButtonLeading = deleteButton.leadingAnchor.constraint(equalTo: leadingAnchor)
        deleteButtonTrailing = deleteButton.trailingAnchor.constraint(equalTo: trailingAnchor)

        NSLayoutConstraint.activate([
            deleteBackground.topAnchor.constraint(equalTo: topAnchor),
            deleteBackground.bottomAnchor.constraint(equalTo: bottomAnchor),
            deleteBackgroundWidth!,

            deleteButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            deleteButton.widthAnchor.constraint(equalToConstant: actionWidth),

            contentContainer.leadingAnchor.constraint(equalTo: leadingAnchor),
            contentContainer.trailingAnchor.constraint(equalTo: trailingAnchor),
            contentContainer.topAnchor.constraint(equalTo: topAnchor),
            contentContainer.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])

        contentContainer.addGestureRecognizer(panGesture)
        contentContainer.addGestureRecognizer(tapGesture)
        updateDeleteSideConstraints()
        updateTapEnabled()
        applyOffset(0)
    }

    private func updateDeleteSideConstraints() {
        deleteBackgroundLeading?.isActive = isLeading
        deleteBackgroundTrailing?.isActive = !isLeading
        deleteButtonLeading?.isActive = isLeading
        deleteButtonTrailing?.isActive = !isLeading
    }

    func updateInteractionCallbacks() {
        updateTapEnabled()
    }

    private func updateTapEnabled() {
        if usesHandleStrip {
            tapGesture.isEnabled = isOpen
        } else {
            tapGesture.isEnabled = onTap != nil || isOpen
        }
    }

    override var intrinsicContentSize: CGSize {
        guard contentView != nil else {
            return CGSize(width: UIView.noIntrinsicMetric, height: UIView.noIntrinsicMetric)
        }
        let width = bounds.width > 1 ? bounds.width : UIScreen.main.bounds.width - (ExTrainTheme.screenPadding * 2)
        let height = fittingHeight(for: width)
        return CGSize(width: UIView.noIntrinsicMetric, height: height)
    }

    func fittingHeight(for width: CGFloat) -> CGFloat {
        guard let view = contentView else { return 0 }
        return view.systemLayoutSizeFitting(
            CGSize(width: width, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        ).height
    }

    // MARK: - Gestures

    @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
        let translationX = gesture.translation(in: self).x

        switch gesture.state {
        case .began:
            panStartOffset = currentOffset
            contentContainer.layer.removeAllAnimations()
            deleteBackground.layer.removeAllAnimations()

        case .changed:
            applyOffset(clamped(panStartOffset + translationX), disableActions: true)

        case .ended, .cancelled:
            settle(projected: panStartOffset + translationX, velocity: gesture.velocity(in: self).x)

        default:
            break
        }
    }

    @objc private func handleTap() {
        if isOpen {
            close(animated: true)
        } else {
            onTap?()
        }
    }

    @objc private func handleDeleteTap() {
        Haptics.medium()
        onDelete?()
        close(animated: false)
    }

    override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard gestureRecognizer === panGesture else { return true }

        // Once open (or mid-drag), allow closing from anywhere on the row.
        if isOpen || abs(currentOffset) > 0.5 { return true }

        let point = panGesture.location(in: self)

        switch handleMode {
        case .trailingStrip(let width):
            return point.x >= bounds.width - width
        case .leadingStrip(let width):
            return point.x <= width
        case .trailingFullRow:
            let velocity = panGesture.velocity(in: self)
            if abs(velocity.x) + abs(velocity.y) < 24 { return true }
            return abs(velocity.x) >= abs(velocity.y)
        }
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
    ) -> Bool {
        false
    }

    // MARK: - Motion

    /// 1:1 finger tracking with a hard stop at rest — no spring while dragging.
    private func clamped(_ raw: CGFloat) -> CGFloat {
        if isLeading {
            return max(0, min(actionWidth + 12, raw))
        }
        return min(0, max(-actionWidth - 12, raw))
    }

    private func applyOffset(_ offset: CGFloat, disableActions: Bool = false) {
        currentOffset = offset
        isOpen = isLeading ? offset > actionWidth * 0.5 : offset < -actionWidth * 0.5

        let revealWidth = min(actionWidth, abs(offset))
        deleteBackgroundWidth?.constant = revealWidth
        deleteBackground.isHidden = revealWidth < 0.5
        deleteButton.isHidden = !isOpen

        if disableActions {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
        }
        contentContainer.transform = CGAffineTransform(translationX: offset, y: 0)
        if disableActions {
            CATransaction.commit()
        }

        updateTapEnabled()
    }

    private func settle(projected: CGFloat, velocity: CGFloat) {
        let openThreshold = actionWidth * 0.4
        let target: CGFloat

        if isLeading {
            let open = projected > openThreshold || velocity > 400
            target = open ? actionWidth : 0
        } else {
            let open = projected < -openThreshold || velocity < -400
            target = open ? -actionWidth : 0
        }

        isOpen = target != 0
        UIView.animate(
            withDuration: 0.25,
            delay: 0,
            usingSpringWithDamping: 0.92,
            initialSpringVelocity: min(1.2, abs(velocity) / max(actionWidth, 1)),
            options: [.allowUserInteraction, .beginFromCurrentState, .curveEaseOut]
        ) {
            self.applyOffset(target)
            self.layoutIfNeeded()
        } completion: { _ in
            self.currentOffset = target
        }
    }

    private func close(animated: Bool) {
        isOpen = false
        guard animated else {
            applyOffset(0)
            currentOffset = 0
            return
        }
        UIView.animate(withDuration: 0.22, delay: 0, options: [.curveEaseOut, .beginFromCurrentState]) {
            self.applyOffset(0)
            self.layoutIfNeeded()
        } completion: { _ in
            self.currentOffset = 0
        }
    }
}
