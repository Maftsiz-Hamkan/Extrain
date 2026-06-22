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

    @State private var resetToken = 0

    var body: some View {
        SwipeToDeleteRepresentable(
            onDelete: onDelete,
            handle: handle,
            onTap: onTap,
            resetToken: resetToken,
            content: content
        )
        .frame(maxWidth: .infinity)
        .fixedSize(horizontal: false, vertical: true)
        .onDisappear {
            resetToken += 1
        }
    }
}

// MARK: - Representable

private struct SwipeToDeleteRepresentable<Content: View>: UIViewRepresentable {
    var onDelete: () -> Void
    var handle: SwipeToDeleteHandle
    var onTap: (() -> Void)?
    var resetToken: Int
    var content: Content

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> SwipeRowUIView {
        let row = SwipeRowUIView()
        row.onDelete = { onDelete() }
        row.onTap = onTap
        row.setHandle(handle)
        row.lastResetToken = resetToken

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
        row.resetIfNeeded(resetToken)
        context.coordinator.hosting?.rootView = content
        row.setNeedsLayout()
        row.invalidateIntrinsicContentSize()
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: SwipeRowUIView, context: Context) -> CGSize? {
        let width = proposal.width ?? LayoutFallback.contentWidth - (ExTrainTheme.screenPadding * 2)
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
    private static weak var openRow: SwipeRowUIView?

    var onDelete: (() -> Void)?
    var onTap: (() -> Void)?
    var lastResetToken = 0

    private let actionWidth: CGFloat = 76
    private let actionCornerRadius: CGFloat = ExTrainTheme.cornerRadius

    private let deleteBackground = UIView()
    private let deleteButton = UIButton(type: .system)
    private let contentContainer = UIView()
    private let contentContainerMask = CAShapeLayer()
    private let contentBackingView = UIView()
    private let contentBackingMask = CAShapeLayer()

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
        contentContainer.insertSubview(view, aboveSubview: contentBackingView)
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
        deleteBackground.layer.cornerRadius = actionCornerRadius
        deleteBackground.layer.cornerCurve = .continuous
        deleteBackground.layer.masksToBounds = true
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
        contentContainer.layer.mask = contentContainerMask
        addSubview(contentContainer)

        contentBackingView.backgroundColor = UIColor(ExTrainTheme.surface)
        contentBackingView.translatesAutoresizingMaskIntoConstraints = false
        contentBackingView.isHidden = true
        contentBackingView.layer.mask = contentBackingMask
        contentContainer.addSubview(contentBackingView)

        deleteBackgroundLeading = deleteBackground.leadingAnchor.constraint(equalTo: leadingAnchor)
        deleteBackgroundTrailing = deleteBackground.trailingAnchor.constraint(equalTo: trailingAnchor)
        deleteBackgroundWidth = deleteBackground.widthAnchor.constraint(equalToConstant: actionWidth)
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

            contentBackingView.leadingAnchor.constraint(equalTo: contentContainer.leadingAnchor),
            contentBackingView.trailingAnchor.constraint(equalTo: contentContainer.trailingAnchor),
            contentBackingView.topAnchor.constraint(equalTo: contentContainer.topAnchor),
            contentBackingView.bottomAnchor.constraint(equalTo: contentContainer.bottomAnchor),
        ])

        contentContainer.addGestureRecognizer(panGesture)
        contentContainer.addGestureRecognizer(tapGesture)
        updateDeleteSideConstraints()
        updateTapEnabled()
        applyOffset(0)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        updateContentMasks(revealProgress: min(1, abs(currentOffset) / actionWidth))
    }

    private func updateDeleteSideConstraints() {
        deleteBackgroundLeading?.isActive = isLeading
        deleteBackgroundTrailing?.isActive = !isLeading
        deleteButtonLeading?.isActive = isLeading
        deleteButtonTrailing?.isActive = !isLeading

        deleteBackground.layer.maskedCorners = isLeading
            ? [.layerMinXMinYCorner, .layerMinXMaxYCorner]
            : [.layerMaxXMinYCorner, .layerMaxXMaxYCorner]
    }

    func updateInteractionCallbacks() {
        updateTapEnabled()
    }

    func resetIfNeeded(_ resetToken: Int) {
        guard resetToken != lastResetToken else { return }
        lastResetToken = resetToken
        close(animated: false)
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
        let width = bounds.width > 1 ? bounds.width : LayoutFallback.contentWidth - (ExTrainTheme.screenPadding * 2)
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
            closeOpenRowIfNeeded()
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
            closeOpenRowIfNeeded()
            onTap?()
        }
    }

    @objc private func handleDeleteTap() {
        Haptics.medium()
        onDelete?()
        close(animated: false)
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil {
            close(animated: false)
        }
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

        let dragWidth = abs(offset)
        let revealWidth = min(actionWidth, dragWidth)
        let revealProgress = revealWidth / actionWidth
        deleteBackgroundWidth?.constant = max(actionWidth, dragWidth)
        deleteBackground.isHidden = revealWidth < 0.5
        deleteButton.isHidden = !isOpen
        contentBackingView.isHidden = revealWidth < 0.5
        updateContentMasks(revealProgress: revealProgress)

        if disableActions {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
        }
        contentContainer.transform = CGAffineTransform(translationX: offset, y: 0)
        if disableActions {
            CATransaction.commit()
        }

        if isOpen {
            Self.openRow = self
        } else if Self.openRow === self {
            Self.openRow = nil
        }

        updateTapEnabled()
    }

    private func closeOpenRowIfNeeded() {
        guard let openRow = Self.openRow, openRow !== self else { return }
        openRow.close(animated: true)
    }

    private func updateContentMasks(revealProgress: CGFloat) {
        let activeRadius = actionCornerRadius * (1 - revealProgress)
        let leadingRadius = isLeading ? activeRadius : actionCornerRadius
        let trailingRadius = isLeading ? actionCornerRadius : activeRadius

        contentContainerMask.frame = contentContainer.bounds
        contentContainerMask.path = roundedRectPath(
            in: contentContainer.bounds,
            topLeft: leadingRadius,
            topRight: trailingRadius,
            bottomLeft: leadingRadius,
            bottomRight: trailingRadius
        ).cgPath

        contentBackingMask.frame = contentBackingView.bounds
        contentBackingMask.path = roundedRectPath(
            in: contentBackingView.bounds,
            topLeft: leadingRadius,
            topRight: trailingRadius,
            bottomLeft: leadingRadius,
            bottomRight: trailingRadius
        ).cgPath
    }

    private func roundedRectPath(
        in rect: CGRect,
        topLeft: CGFloat,
        topRight: CGFloat,
        bottomLeft: CGFloat,
        bottomRight: CGFloat
    ) -> UIBezierPath {
        let maxRadius = min(rect.width, rect.height) / 2
        let topLeft = min(topLeft, maxRadius)
        let topRight = min(topRight, maxRadius)
        let bottomLeft = min(bottomLeft, maxRadius)
        let bottomRight = min(bottomRight, maxRadius)

        let path = UIBezierPath()
        path.move(to: CGPoint(x: rect.minX + topLeft, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - topRight, y: rect.minY))
        path.addArcIfNeeded(center: CGPoint(x: rect.maxX - topRight, y: rect.minY + topRight), radius: topRight, startAngle: -.pi / 2, endAngle: 0)
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - bottomRight))
        path.addArcIfNeeded(center: CGPoint(x: rect.maxX - bottomRight, y: rect.maxY - bottomRight), radius: bottomRight, startAngle: 0, endAngle: .pi / 2)
        path.addLine(to: CGPoint(x: rect.minX + bottomLeft, y: rect.maxY))
        path.addArcIfNeeded(center: CGPoint(x: rect.minX + bottomLeft, y: rect.maxY - bottomLeft), radius: bottomLeft, startAngle: .pi / 2, endAngle: .pi)
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + topLeft))
        path.addArcIfNeeded(center: CGPoint(x: rect.minX + topLeft, y: rect.minY + topLeft), radius: topLeft, startAngle: .pi, endAngle: .pi * 1.5)
        path.close()
        return path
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
        if Self.openRow === self {
            Self.openRow = nil
        }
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

private extension UIBezierPath {
    func addArcIfNeeded(center: CGPoint, radius: CGFloat, startAngle: CGFloat, endAngle: CGFloat) {
        guard radius > 0 else { return }
        addArc(withCenter: center, radius: radius, startAngle: startAngle, endAngle: endAngle, clockwise: true)
    }
}

private struct SwipeToDeletePreviewRow: View {
    let title: String
    let detail: String
    let handle: SwipeToDeleteHandle

    var body: some View {
        SwipeToDelete(
            onDelete: {},
            handle: handle,
            onTap: {}
        ) {
            HStack(spacing: 12) {
                Image(systemName: "dumbbell.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(ExTrainTheme.accentGradient))

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(ExTrainTheme.textPrimary)

                    Text(detail)
                        .font(.subheadline)
                        .foregroundStyle(ExTrainTheme.textSecondary)
                }

                Spacer()

                Image(systemName: "chevron.left")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(ExTrainTheme.textTertiary)
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: ExTrainTheme.smallCornerRadius, style: .continuous)
                    .fill(ExTrainTheme.surface)
            )
        }
    }
}

private struct SwipeToDeletePreview: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Swipe To Delete")
                .font(.title2.bold())
                .foregroundStyle(ExTrainTheme.textPrimary)

            VStack(spacing: 12) {
                SwipeToDeletePreviewRow(
                    title: "Full row swipe",
                    detail: "Swipe left anywhere on the row",
                    handle: .trailingFullRow
                )

                SwipeToDeletePreviewRow(
                    title: "Trailing handle",
                    detail: "Swipe from the right edge",
                    handle: .trailingHandle(width: 72)
                )

                SwipeToDeletePreviewRow(
                    title: "Leading handle",
                    detail: "Swipe from the left edge",
                    handle: .leading(width: 72)
                )
            }

            Spacer(minLength: 0)
        }
        .padding(ExTrainTheme.screenPadding)
        .frame(width: 393, height: 360, alignment: .topLeading)
        .background(ExTrainTheme.background)
        .preferredColorScheme(ExTrainTheme.preference.colorScheme)
    }
}

#Preview("Swipe To Delete") {
    SwipeToDeletePreview()
}
