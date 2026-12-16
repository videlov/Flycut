//
//  SettingsWindowController.swift
//  Flycut
//
//  Flycut by Gennadiy Potapov and contributors. Based on Jumpcut by Steve Cook.
//
//  This code is open-source software subject to the MIT License; see the homepage
//  at <https://github.com/TermiT/Flycut> for details.
//

import AppKit
import SwiftUI

/// The Settings window: a toolbar with one tab per page, each page a SwiftUI form.
@objc(FCSettingsWindowController)
final class SettingsWindowController: NSWindowController, NSWindowDelegate {
    private let model: SettingsModel

    @objc init(delegate: SettingsDelegate) {
        model = SettingsModel()
        model.delegate = delegate
        let tabs = SettingsTabViewController(model: model)
        let window = NSWindow(contentViewController: tabs)
        window.styleMask = [.titled, .closable]
        window.toolbarStyle = .preference
        window.isReleasedWhenClosed = false
        // like the old preferences panel: on the current Space, wherever Flycut is opened
        window.collectionBehavior = [.moveToActiveSpace]
        super.init(window: window)
        window.delegate = self
        // like a menu, Settings close once the user switches to another app
        NotificationCenter.default.addObserver(self, selector: #selector(appDidResignActive(_:)),
                                               name: NSApplication.didResignActiveNotification, object: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    @objc func showSettings() {
        model.reload()
        guard let window else { return }
        if !window.isVisible {
            window.center()
        }
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    func windowDidResignKey(_ notification: Notification) {
        model.stopRecording()
    }

    func windowWillClose(_ notification: Notification) {
        model.stopRecording()
    }

    @objc private func appDidResignActive(_ notification: Notification) {
        window?.close()
    }
}

/// Toolbar tabs that resize the window to the size of each page.
private final class SettingsTabViewController: NSTabViewController {
    init(model: SettingsModel) {
        super.init(nibName: nil, bundle: nil)
        tabStyle = .toolbar
        transitionOptions = [.crossfade, .allowUserInteraction]
        canPropagateSelectedChildViewControllerTitle = true

        for page in SettingsPage.allCases {
            let content = page.content
                .frame(width: SettingsPage.width, height: page.height)
                .environmentObject(model)
            let host = NSHostingController(rootView: AnyView(content))
            host.sizingOptions = [.preferredContentSize]
            host.title = page.title

            let item = NSTabViewItem(viewController: host)
            item.identifier = page.rawValue
            item.label = page.title
            item.image = NSImage(systemSymbolName: page.symbol, accessibilityDescription: page.title)
            addTabViewItem(item)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func tabView(_ tabView: NSTabView, didSelect tabViewItem: NSTabViewItem?) {
        super.tabView(tabView, didSelect: tabViewItem)
        guard let window = view.window, let size = tabViewItem?.viewController?.preferredContentSize,
              size != .zero
        else { return }

        // keep the top left corner in place, as macOS settings windows do
        let contentRect = window.contentRect(forFrameRect: window.frame)
        var frame = window.frameRect(forContentRect: NSRect(origin: contentRect.origin, size: size))
        frame.origin.y = window.frame.maxY - frame.height
        window.setFrame(frame, display: true, animate: window.isVisible)
    }
}
