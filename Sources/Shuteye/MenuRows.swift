import AppKit
import ShuteyeCore

/// Measurements shared by the menu's custom rows.
enum MenuMetrics {
    static let width: CGFloat = 290
    /// Lines custom rows up with the text of ordinary menu items.
    static let inset: CGFloat = 16
}

/// A menu row with an icon, a title and a smaller line below it, highlighted like any menu item.
class MenuRow: NSView {
    fileprivate let title = NSTextField(labelWithString: "")
    fileprivate let accessory = NSImageView()
    private let onSelect: () -> Void

    fileprivate init(icon image: NSImage?, detail text: String, onSelect: @escaping () -> Void) {
        self.onSelect = onSelect
        super.init(frame: NSRect(x: 0, y: 0, width: MenuMetrics.width, height: 44))
        autoresizingMask = .width

        let icon = NSImageView()
        icon.image = image
        icon.contentTintColor = .labelColor

        title.font = .menuFont(ofSize: 0)

        let detail = NSTextField(labelWithString: text)
        detail.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        detail.textColor = .secondaryLabelColor

        let labels = NSStackView(views: [title, detail])
        labels.orientation = .vertical
        labels.alignment = .leading
        labels.spacing = 1

        for view in [icon, labels, accessory] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        NSLayoutConstraint.activate([
            icon.leadingAnchor.constraint(equalTo: leadingAnchor, constant: MenuMetrics.inset),
            icon.widthAnchor.constraint(equalToConstant: 18),
            icon.heightAnchor.constraint(equalToConstant: 18),
            icon.centerYAnchor.constraint(equalTo: centerYAnchor),
            labels.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 10),
            labels.centerYAnchor.constraint(equalTo: centerYAnchor),
            labels.trailingAnchor.constraint(lessThanOrEqualTo: accessory.leadingAnchor, constant: -8),
            accessory.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -MenuMetrics.inset),
            accessory.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])

        setAccessibilityElement(true)
        setAccessibilityHelp(text)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    fileprivate func setTitle(_ text: String) {
        title.stringValue = text
        setAccessibilityLabel(text)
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

/// One mode in the menu: its eye, name and what it does, with a checkmark when it's chosen.
/// Clicking it leaves the menu open so the change can be seen.
final class ModeMenuRow: MenuRow {
    init(mode: SleepMode, isSelected: Bool, onSelect: @escaping () -> Void) {
        super.init(icon: EyeIcon.image(for: mode), detail: mode.detail, onSelect: onSelect)
        setTitle(mode.title)
        accessory.image = NSImage(systemSymbolName: "checkmark", accessibilityDescription: nil)
        accessory.symbolConfiguration = .init(pointSize: 13, weight: .semibold)
        accessory.contentTintColor = .controlAccentColor
        setAccessibilityRole(.radioButton)
        show(isSelected)
    }

    func show(_ isSelected: Bool) {
        accessory.isHidden = !isSelected
        setAccessibilityValue(isSelected)
    }
}

/// Something worth knowing, which clicking the row leads to doing something about.
final class NoticeMenuRow: MenuRow {
    override init(icon: NSImage?, detail: String, onSelect: @escaping () -> Void) {
        super.init(icon: icon, detail: detail, onSelect: onSelect)
        setAccessibilityRole(.button)
    }

    func show(_ notice: String) {
        setTitle(notice)
    }

    static let warningIcon = NSImage(systemSymbolName: "exclamationmark.triangle.fill", accessibilityDescription: "Warning")?
        .withSymbolConfiguration(.init(pointSize: 14, weight: .regular).applying(.init(paletteColors: [.white, .systemOrange])))
    static let updateIcon = NSImage(systemSymbolName: "arrow.down.circle", accessibilityDescription: "Update")?
        .withSymbolConfiguration(.init(pointSize: 14, weight: .regular))
}
