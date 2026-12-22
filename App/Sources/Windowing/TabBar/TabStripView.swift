import AppKit
import ThemeKit

/// The tab bar, drawn in the title bar row next to the window buttons. It
/// replaces the system tab bar's look; the tabs themselves are still the
/// system's window tabs, so tab order, Window menu commands, session restore
/// and closing work as before. Every window in a tab group has its own strip
/// showing the same tabs.
final class TabStripView: NSView {
    private weak var hostWindow: NSWindow?
    private(set) var items: [TabItemView] = []
    /// The line that shows where a dragged tab would go.
    let marker = TabDropMarker()
    /// Where the tab being dragged is held, from its left edge.
    var grabOffset: CGFloat = 0
    private let newTabButton = NSButton()
    private var observations: [NSKeyValueObservation] = []

    init(window: NSWindow) {
        hostWindow = window
        super.init(frame: .zero)
        newTabButton.isBordered = false
        newTabButton.image = NSImage(
            systemSymbolName: "plus",
            accessibilityDescription: String(localized: "New tab")
        )?.withSymbolConfiguration(.init(pointSize: TabBarLayout.closeGlyph + 1, weight: .regular))
        newTabButton.contentTintColor = ColorToken.ink3.color
        newTabButton.target = nil
        newTabButton.action = #selector(NSResponder.newWindowForTab(_:))
        newTabButton.toolTip = String(localized: "New tab (⌘T)")
        addSubview(newTabButton)
        marker.isHidden = true
        addSubview(marker)
        registerForDraggedTypes([TabDrag.pasteboardType])
        NotificationCenter.default.addObserver(
            self, selector: #selector(tabsChanged), name: .editorTabsChanged, object: nil
        )
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    override var mouseDownCanMoveWindow: Bool { false }

    /// Watches the window's tab group; call again when the window may have
    /// joined another group.
    func observeTabGroup() {
        observations = []
        guard let group = hostWindow?.tabGroup else { return reload() }
        // KVO fires on the main thread for these AppKit properties.
        let refresh: @Sendable (NSWindowTabGroup, Any) -> Void = { [weak self] _, _ in
            MainActor.assumeIsolated { self?.reload() }
        }
        observations = [
            group.observe(\.windows, changeHandler: refresh),
            group.observe(\.selectedWindow, changeHandler: refresh),
        ]
        reload()
    }

    /// The system tab bar shows under the title bar once a window has two
    /// tabs, and the system refuses to hide it then. It is a title bar
    /// accessory, and the window has no accessories of its own, so hiding
    /// every accessory hides just the system bar.
    private func hideSystemTabBar() {
        for accessory in hostWindow?.titlebarAccessoryViewControllers ?? [] where !accessory.isHidden {
            accessory.isHidden = true
        }
    }

    @objc private func tabsChanged() {
        // A window may have joined or left a group since the last change.
        observeTabGroup()
    }

    var tabWindows: [NSWindow] {
        guard let hostWindow else { return [] }
        return hostWindow.tabGroup?.windows ?? [hostWindow]
    }

    func reload() {
        let windows = tabWindows
        let selected = hostWindow?.tabGroup?.selectedWindow ?? hostWindow
        while items.count < windows.count {
            let item = TabItemView()
            addSubview(item, positioned: .below, relativeTo: marker)
            items.append(item)
        }
        while items.count > windows.count {
            items.removeLast().removeFromSuperview()
        }
        for (item, window) in zip(items, windows) {
            item.title = window.title
            item.isSelected = window === selected
            // The document knows at once; the window catches up later in the event.
            item.isEdited = (window.windowController?.document as? NSDocument)?.isDocumentEdited
                ?? window.isDocumentEdited
            item.onSelect = { [weak window] in
                guard let window else { return }
                window.tabGroup?.selectedWindow = window
                window.makeKeyAndOrderFront(nil)
            }
            item.onClose = { [weak window] in window?.performClose(nil) }
        }
        hideSystemTabBar()
        needsLayout = true
    }

    override func layout() {
        super.layout()
        let available = bounds.width - TabBarLayout.newTabWidth
        let width = items.isEmpty ? 0 : min(TabBarLayout.maxTabWidth, available / CGFloat(items.count))
        for (index, item) in items.enumerated() {
            item.frame = NSRect(x: CGFloat(index) * width, y: 0, width: width, height: bounds.height)
        }
        newTabButton.frame = NSRect(
            x: CGFloat(items.count) * width,
            y: 0,
            width: TabBarLayout.newTabWidth,
            height: bounds.height
        )
    }

    /// Double-clicking the empty part of the bar opens a new tab.
    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        if let index = items.firstIndex(where: { $0.frame.contains(point) }) {
            trackDrag(of: index, from: event)
        } else if event.clickCount == 2 {
            NSApp.sendAction(#selector(NSResponder.newWindowForTab(_:)), to: nil, from: self)
        }
    }
}

/// Ink, like the underline of the tab in front.
final class TabDropMarker: NSView {
    override func draw(_: NSRect) {
        ColorToken.ink.color.setFill()
        bounds.fill()
    }
}

extension Notification.Name {
    /// A tab's title or unsaved state changed, or a tab opened or closed.
    static let editorTabsChanged = Notification.Name("BrudTextEditorTabsChanged")
}

enum TabBarLayout {
    /// The title bar row with the tabs is a little taller than the system's.
    static let fontSize: CGFloat = 12.5
    static let horizontalPadding: CGFloat = 14
    static let maxTabWidth: CGFloat = 180
    static let newTabWidth: CGFloat = 32
    static let underlineHeight: CGFloat = 2
    static let underlineInset: CGFloat = 8
    static let closeGlyph: CGFloat = 9
    static let editedGlyph: CGFloat = 6
    /// The close button's clickable size; the glyph inside is small.
    static let closeTarget: CGFloat = 24
    static let closeInset: CGFloat = 4
    /// The title bar row's height with the compact toolbar.
    static let height: CGFloat = 40
    /// Space for the close, minimise and zoom buttons before the first tab.
    static let leadingInset: CGFloat = 78
    static let dragThreshold: CGFloat = 6
}
