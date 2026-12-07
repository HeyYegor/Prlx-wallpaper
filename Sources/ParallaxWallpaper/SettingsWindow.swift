import AppKit
import WallpaperCore

final class SettingsWindowController: NSWindowController, NSTextFieldDelegate {
    private var calibration: Calibration
    private var appearance: Appearance
    private let onChange: (Calibration, Appearance) -> Void

    private let screenPopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let gainSlider = NSSlider(value: 2.5, minValue: 1, maxValue: 6, target: nil, action: nil)
    private let gainLabel = NSTextField(labelWithString: "")
    private let themePopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let heroPopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let clockPopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let fontPopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let nameField = NSTextField()
    private let colorWell = NSColorWell()
    private let resetColorButton = NSButton(title: "Theme default", target: nil, action: nil)
    private let brightnessSlider = NSSlider(value: 1, minValue: 0.2, maxValue: 2, target: nil, action: nil)
    private let brightnessLabel = NSTextField(labelWithString: "")

    init(calibration: Calibration, appearance: Appearance,
         onChange: @escaping (Calibration, Appearance) -> Void) {
        self.calibration = calibration
        self.appearance = appearance
        self.onChange = onChange
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 460, height: 420),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = "Parallax Wallpaper Settings"
        window.isReleasedWhenClosed = false
        super.init(window: window)

        themePopup.addItems(withTitles: Theme.allCases.map { $0.title })
        heroPopup.addItems(withTitles: HeroKind.allCases.map { $0.title })
        clockPopup.addItems(withTitles: ClockStyle.allCases.map { $0.title })
        fontPopup.addItems(withTitles: FontDesign.allCases.map { $0.title })
        for p in [screenPopup, themePopup, heroPopup, clockPopup, fontPopup] {
            p.target = self; p.action = #selector(changed)
        }
        for s in [gainSlider, brightnessSlider] {
            s.target = self; s.action = #selector(changed)
            s.widthAnchor.constraint(greaterThanOrEqualToConstant: 170).isActive = true
        }
        nameField.delegate = self
        nameField.widthAnchor.constraint(greaterThanOrEqualToConstant: 200).isActive = true
        colorWell.target = self; colorWell.action = #selector(colorChanged)
        colorWell.widthAnchor.constraint(equalToConstant: 48).isActive = true
        resetColorButton.target = self; resetColorButton.action = #selector(resetColor)

        func row(_ title: String, _ views: [NSView]) -> NSStackView {
            let label = NSTextField(labelWithString: title)
            label.widthAnchor.constraint(equalToConstant: 130).isActive = true
            let r = NSStackView(views: [label] + views)
            r.orientation = .horizontal
            r.spacing = 8
            return r
        }
        func header(_ t: String) -> NSTextField {
            let l = NSTextField(labelWithString: t)
            l.font = NSFont.boldSystemFont(ofSize: 12)
            l.textColor = .secondaryLabelColor
            return l
        }

        let stack = NSStackView(views: [
            header("MOTION"),
            row("Screen you sit at:", [screenPopup]),
            row("Motion strength:", [gainSlider, gainLabel]),
            header("DESIGN"),
            row("Design:", [themePopup]),
            row("Character:", [heroPopup]),
            row("Clock style:", [clockPopup]),
            header("BIG WORD"),
            row("Text:", [nameField]),
            row("Font:", [fontPopup]),
            row("Letter colour:", [colorWell, resetColorButton]),
            row("Brightness:", [brightnessSlider, brightnessLabel])
        ])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        stack.edgeInsets = NSEdgeInsets(top: 18, left: 20, bottom: 20, right: 20)
        window.contentView = stack
        window.setContentSize(stack.fittingSize)
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("not supported") }

    func refresh() {
        screenPopup.removeAllItems()
        screenPopup.addItems(withTitles: NSScreen.screens.map { $0.localizedName })
        screenPopup.selectItem(at: min(calibration.screenIndex, max(0, NSScreen.screens.count - 1)))
        gainSlider.doubleValue = calibration.motionGain
        gainLabel.stringValue = String(format: "%.1fx", calibration.motionGain)
        themePopup.selectItem(at: Theme.allCases.firstIndex(of: appearance.theme) ?? 0)
        heroPopup.selectItem(at: HeroKind.allCases.firstIndex(of: appearance.hero) ?? 0)
        clockPopup.selectItem(at: ClockStyle.allCases.firstIndex(of: appearance.clock) ?? 0)
        fontPopup.selectItem(at: FontDesign.allCases.firstIndex(of: appearance.font) ?? 0)
        nameField.stringValue = appearance.headline
        brightnessSlider.doubleValue = appearance.brightness
        brightnessLabel.stringValue = String(format: "%.0f%%", appearance.brightness * 100)
        syncColorWell()
    }

    private func syncColorWell() {
        colorWell.color = (appearance.letterColor ?? appearance.theme.spec.defaultLetter).nsColor
    }

    func show() {
        refresh()
        window?.center()
        showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func controlTextDidChange(_ obj: Notification) { changed() }

    @objc private func colorChanged() {
        appearance.letterColor = RGB(colorWell.color)
        changed()
    }

    @objc private func resetColor() {
        appearance.letterColor = nil
        syncColorWell()
        changed()
    }

    @objc private func changed() {
        func pick<T>(_ all: [T], _ popup: NSPopUpButton, _ fallback: T) -> T {
            let i = popup.indexOfSelectedItem
            return all.indices.contains(i) ? all[i] : fallback
        }
        calibration.screenIndex = max(0, screenPopup.indexOfSelectedItem)
        calibration.motionGain = (gainSlider.doubleValue * 10).rounded() / 10
        appearance.theme = pick(Theme.allCases, themePopup, appearance.theme)
        appearance.hero = pick(HeroKind.allCases, heroPopup, appearance.hero)
        appearance.clock = pick(ClockStyle.allCases, clockPopup, appearance.clock)
        appearance.font = pick(FontDesign.allCases, fontPopup, appearance.font)
        appearance.headline = Appearance.sanitizedHeadline(nameField.stringValue)
        appearance.brightness = min(2, max(0.2, brightnessSlider.doubleValue))
        gainLabel.stringValue = String(format: "%.1fx", calibration.motionGain)
        brightnessLabel.stringValue = String(format: "%.0f%%", appearance.brightness * 100)
        if appearance.letterColor == nil { syncColorWell() }
        onChange(calibration, appearance)
    }
}
