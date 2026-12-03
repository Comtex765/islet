// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

/// AppKit owns tracking, keyboard input and accessibility; the cell only
/// draws the larger filled track used by the notch's level controls. The same
/// control carries the playback position, so every bar in the panel matches.
/// A vertical one is a fader filling from the bottom; the orientation is set
/// outright because AppKit fixes it from the frame it first sees, which under
/// SwiftUI is empty.
struct NotchLevelSlider: NSViewRepresentable {
    @Binding var value: Double
    let label: String
    var range: ClosedRange<Double> = 0...1
    var tint: Color = .white
    var vertical = false
    /// A slimmer drawing can retain the native control's full hit area.
    var trackThickness: CGFloat?
    /// A value worth a tick on the track, such as unity on a fader that boosts.
    var marker: Double?
    var valueLabel: String?
    /// A level moved from outside, by a key, eases to its new place; the
    /// playback position and a drag follow at once.
    var easesChanges = false
    /// A scroll over the bar moves the level; the playback position is not
    /// scrolled, since each step would seek.
    var scrollable = true
    /// Seconds the pointer rests on the bar before the wheel moves it; until
    /// then a scroll goes on to the list around it. The bar swells a little
    /// once it is ready, and while it is dragged.
    var scrollDelay: Double = 0
    /// Drawn past the marker instead of the tint, for a level that boosts.
    var boostTint: Color?
    var onEditingChanged: ((Bool) -> Void)?

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSSlider, context: Context) -> CGSize? {
        vertical ? CGSize(width: proposal.width ?? 28, height: proposal.height ?? 180)
            : CGSize(width: proposal.width ?? 180, height: proposal.height ?? 28)
    }

    func makeNSView(context: Context) -> NSSlider {
        let slider = NotchLevelControl()
        let cell = NotchLevelCell()
        slider.trackingChanged = { [weak coordinator = context.coordinator] editing in
            coordinator?.trackingChanged(editing)
        }
        cell.trackingChanged = { [weak coordinator = context.coordinator] editing in
            coordinator?.trackingChanged(editing)
        }
        slider.cell = cell
        slider.isVertical = vertical
        slider.minValue = 0
        slider.maxValue = 1
        slider.isContinuous = true
        slider.altIncrementValue = 0.01
        slider.target = context.coordinator
        slider.action = #selector(Coordinator.changed(_:))
        slider.setAccessibilityLabel(label)
        context.coordinator.slider = slider
        return slider
    }

    static func dismantleNSView(_ slider: NSSlider, coordinator: Coordinator) {
        (slider as? NotchLevelControl)?.cancelScroll()
        (slider as? NotchLevelControl)?.stopWaiting()
        coordinator.stopEasing()
    }

    func updateNSView(_ slider: NSSlider, context: Context) {
        context.coordinator.parent = self
        let lower = range.lowerBound
        let upper = max(lower, range.upperBound)
        if slider.minValue != lower { slider.minValue = lower }
        if slider.maxValue != upper { slider.maxValue = upper }
        if slider.isVertical != vertical { slider.isVertical = vertical }
        (slider as? NotchLevelControl)?.scrollable = scrollable
        (slider as? NotchLevelControl)?.scrollDelay = scrollDelay
        (slider.cell as? NotchLevelCell)?.fill = NSColor(tint)
        (slider.cell as? NotchLevelCell)?.boostFill = boostTint.map(NSColor.init)
        (slider.cell as? NotchLevelCell)?.marker = marker
        (slider.cell as? NotchLevelCell)?.trackThickness = trackThickness
        let bounded = value.isFinite ? min(upper, max(lower, value)) : lower
        if slider.doubleValue != bounded {
            let cell = slider.cell as? NotchLevelCell
            let drawn = cell?.drawnValue ?? slider.doubleValue
            slider.doubleValue = bounded
            // A slider not yet on screen starts at its level rather than
            // filling up from empty each time the page opens.
            if NotchSliderEasing.eases(enabled: easesChanges,
                                       onScreen: slider.window?.occlusionState.contains(.visible) == true,
                                       reduceMotion: context.environment.accessibilityReduceMotion,
                                       tracking: cell?.isTracking != false) {
                context.coordinator.ease(from: drawn, to: bounded)
            } else {
                context.coordinator.stopEasing()
            }
        }
        slider.isEnabled = context.environment.isEnabled
        if !scrollable || !slider.isEnabled { (slider as? NotchLevelControl)?.cancelScroll() }
        let span = upper - lower
        slider.setAccessibilityValueDescription(
            valueLabel ?? "\(Int((span > 0 ? (bounded - lower) / span * 100 : 0).rounded()))%")
        slider.setAccessibilityLabel(label)
    }

    final class Coordinator: NSObject {
        var parent: NotchLevelSlider
        weak var slider: NSSlider?
        private var editing = NotchSliderEditing()
        private var easing: NotchSliderEasing?
        private var timer: Timer?
        init(_ parent: NotchLevelSlider) { self.parent = parent }
        func trackingChanged(_ value: Bool) {
            if value { stopEasing() }
            editing.trackingChanged(value, onEditingChanged: parent.onEditingChanged)
        }

        func ease(from: Double, to: Double) {
            easing = NotchSliderEasing(from: from, to: to, start: CACurrentMediaTime())
            (slider?.cell as? NotchLevelCell)?.drawnValue = from
            guard timer == nil else { return }
            let timer = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] _ in self?.tick() }
            RunLoop.main.add(timer, forMode: .common)
            self.timer = timer
        }

        func stopEasing() {
            timer?.invalidate()
            timer = nil
            easing = nil
            guard let slider, let cell = slider.cell as? NotchLevelCell, cell.drawnValue != nil else { return }
            cell.drawnValue = nil
            slider.needsDisplay = true
        }

        private func tick() {
            guard let easing, let slider, let cell = slider.cell as? NotchLevelCell else { return stopEasing() }
            let step = easing.value(at: CACurrentMediaTime())
            guard !step.done else { return stopEasing() }
            cell.drawnValue = step.value
            slider.needsDisplay = true
        }
        @objc func changed(_ sender: NSSlider) {
            stopEasing()
            editing.valueChanged({ parent.value = sender.doubleValue }, onEditingChanged: parent.onEditingChanged)
        }
    }
}

private final class NotchLevelControl: NSSlider, SliderScrollTarget {
    var scrollable = true
    var acceptsSliderScroll: Bool { scrollable && isEnabled }
    var trackingChanged: ((Bool) -> Void)?
    private var scroll = SliderScroll()
    private var scrolling = false
    private var pendingScrollEvents: [NSEvent] = []
    var scrollDelay: Double = 0 {
        didSet {
            guard scrollDelay != oldValue else { return }
            dwell.delay = scrollDelay
            updateTrackingAreas()
            if scrollDelay == 0 { stopWaiting() }
        }
    }
    private var dwell = SliderScrollDwell(delay: 0)
    private var hoverArea: NSTrackingArea?
    private var armTimer: Timer?
    private var armed = false
    var dragging = false { didSet { if dragging != oldValue { updateEmphasis() } } }
    private var emphasisTarget: CGFloat = 0
    private var emphasisTimer: Timer?

    func cancelScroll() {
        finishScrollEditing()
        scroll = SliderScroll()
        pendingScrollEvents.removeAll()
    }

    private func finishScrollEditing() {
        guard scrolling else { return }
        scrolling = false
        trackingChanged?(false)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil {
            cancelScroll()
            stopWaiting()
        }
    }

    // MARK: Resting before the wheel

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverArea { removeTrackingArea(hoverArea) }
        hoverArea = nil
        guard scrollDelay > 0 else { return }
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                  owner: self, userInfo: nil)
        addTrackingArea(area)
        hoverArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        super.mouseEntered(with: event)
        guard scrollDelay > 0 else { return }
        dwell.entered(at: event.timestamp)
        waitToArm()
    }

    override func mouseExited(with event: NSEvent) {
        super.mouseExited(with: event)
        guard scrollDelay > 0 else { return }
        dwell.exited()
        armTimer?.invalidate()
        armTimer = nil
        setArmed(false)
    }

    /// Forgets the rest and settles the bar, as when it leaves the screen.
    func stopWaiting() {
        armTimer?.invalidate()
        armTimer = nil
        dwell.exited()
        armed = false
        dragging = false
        emphasisTimer?.invalidate()
        emphasisTimer = nil
        emphasisTarget = 0
        if let cell = cell as? NotchLevelCell, cell.emphasis != 0 {
            cell.emphasis = 0
            needsDisplay = true
        }
    }

    private func waitToArm() {
        armTimer?.invalidate()
        armTimer = nil
        guard let armsAt = dwell.armsAt else { return setArmed(false) }
        let wait = armsAt - ProcessInfo.processInfo.systemUptime
        guard wait > 0 else { return armIfResting() }
        setArmed(false)
        let timer = Timer(timeInterval: wait, repeats: false) { [weak self] _ in self?.armIfResting() }
        RunLoop.main.add(timer, forMode: .common)
        armTimer = timer
    }

    private func armIfResting() {
        armTimer = nil
        guard let window, dwell.isArmed(at: ProcessInfo.processInfo.systemUptime) else { return }
        let pointer = convert(window.mouseLocationOutsideOfEventStream, from: nil)
        setArmed(bounds.contains(pointer))
    }

    private func setArmed(_ value: Bool) {
        guard armed != value else { return }
        armed = value
        updateEmphasis()
    }

    private func updateEmphasis() {
        let target: CGFloat = scrollDelay > 0 && isEnabled && (armed || dragging) ? 1 : 0
        guard target != emphasisTarget else { return }
        emphasisTarget = target
        guard let cell = cell as? NotchLevelCell else { return }
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion || window == nil {
            emphasisTimer?.invalidate()
            emphasisTimer = nil
            cell.emphasis = target
            needsDisplay = true
            return
        }
        guard emphasisTimer == nil else { return }
        let timer = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] _ in self?.stepEmphasis() }
        RunLoop.main.add(timer, forMode: .common)
        emphasisTimer = timer
    }

    private func stepEmphasis() {
        guard let cell = cell as? NotchLevelCell else {
            emphasisTimer?.invalidate()
            emphasisTimer = nil
            return
        }
        let step: CGFloat = 1.0 / 60 / 0.16
        cell.emphasis = emphasisTarget > cell.emphasis
            ? min(emphasisTarget, cell.emphasis + step) : max(emphasisTarget, cell.emphasis - step)
        needsDisplay = true
        if cell.emphasis == emphasisTarget {
            emphasisTimer?.invalidate()
            emphasisTimer = nil
        }
    }

    override func mouseDown(with event: NSEvent) {
        cancelScroll()
        super.mouseDown(with: event)
    }

    override func scrollWheel(with event: NSEvent) {
        guard acceptsSliderScroll, maxValue >= minValue else {
            cancelScroll()
            return SliderScroll.pass(event, from: self)
        }
        if scrollDelay > 0, let phase = SliderScroll.phase(of: event),
           !dwell.owns(phase, at: event.timestamp) {
            // Scrolling the list: the bar waits again from here.
            cancelScroll()
            waitToArm()
            return SliderScroll.pass(event, from: self)
        }
        if scroll.verticalOnly != isVertical {
            cancelScroll()
            scroll.verticalOnly = isVertical
        }
        if event.phase.contains(.began) {
            finishScrollEditing()
            pendingScrollEvents.removeAll(keepingCapacity: true)
            scrolling = true
            trackingChanged?(true)
        }
        defer {
            if !event.phase.intersection([.ended, .cancelled]).isEmpty
                || !event.momentumPhase.isEmpty || event.phase.isEmpty {
                finishScrollEditing()
            }
        }
        let outcome = scroll.handle(event, current: doubleValue, range: minValue...maxValue)
        if scroll.isChoosingAxis {
            if event.phase.contains(.began) || event.scrollingDeltaX != 0 || event.scrollingDeltaY != 0 {
                pendingScrollEvents.append(event)
            }
            return
        }
        // The strip gets the original begin and small deltas in order, even
        // when the deciding event only moves up.
        let pending = pendingScrollEvents
        pendingScrollEvents.removeAll()
        switch outcome {
        case .pass: SliderScroll.pass(event, from: self, after: pending)
        case .hold: break
        case .move(let value):
            guard value != doubleValue else { return }
            doubleValue = value
            sendAction(action, to: target)
        }
    }
}

private final class NotchLevelCell: NSSliderCell {
    var fill: NSColor = .white
    var boostFill: NSColor?
    var marker: Double?
    var trackThickness: CGFloat?
    /// How far a bar that waits for the wheel has swelled, from 0 to 1.
    var emphasis: CGFloat = 0
    static let swell: CGFloat = 3
    var trackingChanged: ((Bool) -> Void)?
    /// Where the bar is drawn while it eases to the slider's value.
    var drawnValue: Double?
    private(set) var isTracking = false
    private var isFader: Bool { isVertical }

    override func barRect(flipped: Bool) -> NSRect {
        let bounds = controlView?.bounds ?? .zero
        if var trackThickness {
            trackThickness += emphasis * Self.swell
            return isFader
                ? bounds.insetBy(dx: max(1, (bounds.width - trackThickness) / 2), dy: 1)
                : bounds.insetBy(dx: 1, dy: max(1, (bounds.height - trackThickness) / 2))
        }
        // Proportional so the same control reads as a chunky level bar and as
        // a slim playback position without a second cell.
        return isFader
            ? bounds.insetBy(dx: max(1, bounds.width * 0.11), dy: 1)
            : bounds.insetBy(dx: 1, dy: max(1, bounds.height * 0.11))
    }

    override func startTracking(at startPoint: NSPoint, in controlView: NSView) -> Bool {
        let started = super.startTracking(at: startPoint, in: controlView)
        if started {
            isTracking = true
            (controlView as? NotchLevelControl)?.dragging = true
            trackingChanged?(true)
        }
        return started
    }

    override func stopTracking(last lastPoint: NSPoint, current stopPoint: NSPoint,
                               in controlView: NSView, mouseIsUp flag: Bool) {
        super.stopTracking(last: lastPoint, current: stopPoint, in: controlView, mouseIsUp: flag)
        isTracking = false
        (controlView as? NotchLevelControl)?.dragging = false
        trackingChanged?(false)
    }

    override func drawBar(inside rect: NSRect, flipped: Bool) {
        let track = barRect(flipped: flipped)
        guard track.width > 0, track.height > 0 else { return }
        let radius = min(track.width, track.height) / 2
        let outline = NSBezierPath(roundedRect: track, xRadius: radius, yRadius: radius)
        NSGraphicsContext.saveGraphicsState()
        outline.addClip()
        NSColor.white.withAlphaComponent(0.14 + 0.08 * emphasis).setFill()
        track.fill()
        let span = maxValue - minValue
        let fraction = span > 0 ? min(1, max(0, ((drawnValue ?? doubleValue) - minValue) / span)) : 0
        let opacity: CGFloat = isEnabled ? 0.92 : 0.3
        // A boost past the marker reads apart from the level under it.
        let boostStart: CGFloat? = {
            guard boostFill != nil, let marker, span > 0, marker > minValue, marker < maxValue else { return nil }
            let start = (marker - minValue) / span
            return fraction > start ? start : nil
        }()
        if isFader {
            let height = track.height * fraction
            fill.withAlphaComponent(opacity).setFill()
            NSRect(x: track.minX, y: flipped ? track.maxY - height : track.minY, width: track.width, height: height).fill()
        } else {
            let filled = track.width * (boostStart ?? fraction)
            fill.withAlphaComponent(opacity).setFill()
            NSRect(x: track.minX, y: track.minY, width: filled, height: track.height).fill()
            if let boostStart, let boostFill {
                boostFill.withAlphaComponent(opacity).setFill()
                NSRect(x: track.minX + filled, y: track.minY,
                       width: track.width * (fraction - boostStart), height: track.height).fill()
            }
        }
        if let marker, span > 0, marker > minValue, marker < maxValue {
            let position = (marker - minValue) / span
            NSColor.white.withAlphaComponent(0.45).setFill()
            if isFader {
                let y = flipped ? track.maxY - track.height * position : track.minY + track.height * position
                NSRect(x: track.minX, y: y - 0.5, width: track.width, height: 1).fill()
            } else {
                NSRect(x: track.minX + track.width * position - 0.5, y: track.minY, width: 1, height: track.height).fill()
            }
        }
        NSGraphicsContext.restoreGraphicsState()
    }

    override func drawKnob(_ knobRect: NSRect) {}

    /// The knob is never drawn, so it has no length either. AppKit then maps
    /// the pointer across the whole track, as the fill is drawn, rather than
    /// along a run shortened by half a hidden knob at each end, which left the
    /// fill behind the pointer near the start and ahead of it near the end.
    override func knobRect(flipped: Bool) -> NSRect {
        let knob = super.knobRect(flipped: flipped)
        return isFader ? NSRect(x: knob.minX, y: knob.midY, width: knob.width, height: 0)
            : NSRect(x: knob.midX, y: knob.minY, width: 0, height: knob.height)
    }
}
