// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// The playing app's own volume, the one its window shows, as Music's and
/// Spotify's sliders do. The personal mixer shows it on that app's line, so
/// the island and the player always say the same number. It is read only
/// while the mixer is open, with the consent the playback controls already
/// have; without it the line keeps Vorssaint's own level for the app.
final class NotchPlayerVolume: ObservableObject {
    static let shared = NotchPlayerVolume()
    /// The player whose own volume is known, and that volume from 0 to 1.
    @Published private(set) var pid: Int32?
    @Published private(set) var volume: Double?
    private var availability: NotchMusicAutomation.Availability?
    private let queue = DispatchQueue(label: "com.vorssaint.player-volume", qos: .userInitiated)
    private var timer: Timer?
    private var generation = UUID()
    /// A drag owns the number for a moment, so a read in flight does not
    /// pull the line back.
    private var lastChange: TimeInterval = 0
    private var pending: Int?
    private var sending = false

    private init() {}

    /// From when the mixer appears; the player's own slider can move too,
    /// so it is read again every second and a half.
    func start() {
        guard timer == nil else { return }
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in self?.refresh() }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        generation = UUID()
    }

    func refresh() {
        guard let target = NotchMusicService.shared.playback.flatMap(NotchMusicAutomation.Target.init) else {
            availability = nil
            if pid != nil { pid = nil }
            if volume != nil { volume = nil }
            return
        }
        guard ProcessInfo.processInfo.systemUptime - lastChange > 1 else { return }
        let requested = generation
        queue.async { [weak self] in
            let available = NotchMusicAutomation.inspect(target).flatMap {
                $0.capabilities.soundVolume == nil || $0.access != .granted ? nil : $0
            }
            let level = available.flatMap(NotchMusicAutomation.soundVolume(of:))
            DispatchQueue.main.async {
                guard let self, self.generation == requested,
                      ProcessInfo.processInfo.systemUptime - self.lastChange > 1 else { return }
                self.availability = level == nil ? nil : available
                let player = level == nil ? nil : target.pid
                if self.pid != player { self.pid = player }
                let value = level.map { Double($0) / 100 }
                if self.volume != value { self.volume = value }
            }
        }
    }

    /// Moves the player's own slider. Only the latest level of a drag is
    /// sent once the one before it has been answered.
    func set(_ value: Double) {
        guard let availability else { return }
        let clamped = min(1, max(0, value))
        volume = clamped
        lastChange = ProcessInfo.processInfo.systemUptime
        pending = Int((clamped * 100).rounded())
        guard !sending else { return }
        send(availability)
    }

    private func send(_ availability: NotchMusicAutomation.Availability) {
        guard let level = pending else { sending = false; return }
        pending = nil
        sending = true
        queue.async { [weak self] in
            _ = NotchMusicAutomation.setSoundVolume(level, availability: availability)
            DispatchQueue.main.async { self?.send(availability) }
        }
    }
}
