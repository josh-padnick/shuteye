import AppKit
import ShuteyeCore

/// Measurements shared by the menu's custom rows.
enum MenuMetrics {
    static let width: CGFloat = 290
    /// Lines custom rows up with the text of ordinary menu items.
    static let inset: CGFloat = 16
}

/// One mode in the menu: its eye, name and what it does, with a checkmark when it's chosen.
/// Clicking it leaves the menu open so the change can be seen.
final class ModeMenuRow: NSView {
    private let mode: SleepMode
    private let checkmark = NSImageView()
    private let onSelect: () -> Void

    init(mode: SleepMode, isSelected: Bool, onSelect: @escaping () -> Void) {
        self.mode = mode
        self.onSelect = onSelect
        super.init(frame: NSRect(x: 0, y: 0, width: MenuMetrics.width, height: 44))
        autoresizingMask = .width

        let icon = NSImageView(image: EyeIcon.image(for: mode))
        icon.contentTintColor = .labelColor

        let title = NSTextField(labelWithString: mode.title)
        title.font = .menuFont(ofSize: 0)

        let detail = NSTextField(labelWithString: mode.detail)
        detail.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        detail.textColor = .secondaryLabelColor

        checkmark.image = NSImage(systemSymbolName: "checkmark", accessibilityDescription: nil)
        checkmark.symbolConfiguration = .init(pointSize: 13, weight: .semibold)
        checkmark.contentTintColor = .controlAccentColor

        let text = NSStackView(views: [title, detail])
        text.orientation = .vertical
        text.alignment = .leading
        text.spacing = 1

        for view in [icon, text, checkmark] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        NSLayoutConstraint.activate([
            icon.leadingAnchor.constraint(equalTo: leadingAnchor, constant: MenuMetrics.inset),
            icon.widthAnchor.constraint(equalToConstant: 18),
            icon.heightAnchor.constraint(equalToConstant: 18),
            icon.centerYAnchor.constraint(equalTo: centerYAnchor),
            text.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 10),
            text.centerYAnchor.constraint(equalTo: centerYAnchor),
            text.trailingAnchor.constraint(lessThanOrEqualTo: checkmark.leadingAnchor, constant: -8),
            checkmark.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -MenuMetrics.inset),
            checkmark.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])

        setAccessibilityElement(true)
        setAccessibilityRole(.radioButton)
        setAccessibilityLabel(mode.title)
        setAccessibilityHelp(mode.detail)
        show(isSelected)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func show(_ isSelected: Bool) {
        checkmark.isHidden = !isSelected
        setAccessibilityValue(isSelected)
    }

    /// The menu redraws the row as the pointer or arrow keys reach and leave it.
    override func draw(_ dirtyRect: NSRect) {
        guard enclosingMenuItem?.isHighlighted == true else { return }
        NSColor.labelColor.withAlphaComponent(0.08).setFill()
        NSBezierPath(roundedRect: bounds.insetBy(dx: 5, dy: 0), xRadius: 8, yRadius: 8).fill()
    }

    override func mouseUp(with event: NSEvent) {
        if bounds.contains(convert(event.locationInWindow, from: nil)) {
            onSelect()
        }
    }

    override func accessibilityPerformPress() -> Bool {
        onSelect()
        return true
    }
}
