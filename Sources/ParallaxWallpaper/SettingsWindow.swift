import AppKit
import WallpaperCore

final class SettingsWindowController: NSWindowController {
    private let popup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let slider = NSSlider(value: 60, minValue: 25, maxValue: 150, target: nil, action: nil)
    private let valueLabel = NSTextField(labelWithString: "")
    private var calibration: Calibration
    private let onChange: (Calibration) -> Void

    init(calibration: Calibration, onChange: @escaping (Calibration) -> Void) {
        self.calibration = calibration
        self.onChange = onChange
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 360, height: 150),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = "Parallax Wallpaper Settings"
        window.isReleasedWhenClosed = false
        super.init(window: window)

        popup.target = self; popup.action = #selector(changed)
        slider.target = self; slider.action = #selector(changed)

        let screenRow = NSStackView(views: [NSTextField(labelWithString: "Screen you sit in front of:"), popup])
        let distRow = NSStackView(views: [NSTextField(labelWithString: "Viewing distance:"), slider, valueLabel])
        for r in [screenRow, distRow] { r.orientation = .horizontal; r.spacing = 8 }
        slider.widthAnchor.constraint(greaterThanOrEqualToConstant: 140).isActive = true
        let stack = NSStackView(views: [screenRow, distRow])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 14
        stack.edgeInsets = NSEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)
        window.contentView = stack
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("not supported") }

    func refresh() {
        popup.removeAllItems()
        popup.addItems(withTitles: NSScreen.screens.map { $0.localizedName })
        popup.selectItem(at: min(calibration.screenIndex, max(0, NSScreen.screens.count - 1)))
        slider.doubleValue = calibration.viewingDistanceCM
        valueLabel.stringValue = "\(Int(calibration.viewingDistanceCM)) cm"
    }

    func show() {
        refresh()
        window?.center()
        showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func changed() {
        calibration = Calibration(screenIndex: max(0, popup.indexOfSelectedItem),
                                  viewingDistanceCM: slider.doubleValue.rounded())
        valueLabel.stringValue = "\(Int(calibration.viewingDistanceCM)) cm"
        onChange(calibration)
    }
}
