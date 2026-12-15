// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

struct NotchQueueView: View {
    let playback: NotchPlayback
    @ObservedObject private var service = NotchMusicService.shared
    @ObservedObject private var l10n = L10n.shared
    private var text: NotchMusicExtrasStrings { FeatureStrings.notchMusicExtras(l10n.language) }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // A section label under the player, quieter than the songs, and
            // the island's own round button to refresh.
            HStack(spacing: 6) {
                Text(text.queue)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.6))
                Spacer(minLength: 0)
                if service.queueLoading || service.queueActionPending { ProgressView().controlSize(.mini) }
                NotchIconButton(symbol: "arrow.clockwise", title: text.refresh) { service.refreshQueue() }
                    .disabled(service.queueLoading || service.queueActionPending)
            }
            .padding(.horizontal, QueueRow.inset)
            if service.queueActionFailed {
                Text(text.actionFailed).font(.system(size: 11)).foregroundStyle(.orange)
                    .padding(.horizontal, QueueRow.inset)
            }
            if let queue = service.upcoming, !service.upcomingRows.isEmpty {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(service.upcomingRows) { item in
                            QueueRow(item: item, artwork: service.upcomingArtwork[item.id],
                                     canPlay: queue.canPlay,
                                     playable: !service.queueActionPending && !service.upcomingIsHeld,
                                     playNow: text.playNow) { service.playQueued(item) }
                        }
                    }
                }
                // No scroller and no lane kept for one: the rows reach the
                // island's side as far as they start from the other, and the
                // faded edge says more songs follow.
                .scrollIndicators(.never)
                .notchScrollEdgeFade()
            } else if !service.queueLoading {
                NotchEmptyView(symbol: "list.bullet", message: service.upcoming == nil ? text.queueUnavailable : text.queueEmpty) {
                    NotchPillButton(title: text.openPlayer, prominent: true) { RadialNowPlayingApplication.open(playback.track) }
                }
            }
        }
        // The title sits as far below the player as the first verse would.
        .padding(.top, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

/// One song of the queue, a compact line: a double click anywhere on it
/// plays it, as its play button does. The button shows with the pointer,
/// so the list reads as songs, not a column of play signs.
private struct QueueRow: View {
    /// The songs sit this far inside the light that marks the row, and the
    /// label and refresh button above line up with them.
    static let inset: CGFloat = 6
    let item: NotchQueueItem
    let artwork: NSImage?
    let canPlay: Bool
    let playable: Bool
    let playNow: String
    let play: () -> Void
    @State private var hovered = false
    private var lit: Bool { hovered && canPlay && playable }

    var body: some View {
        HStack(spacing: 8) {
            NotchArtwork(image: artwork, size: 28)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.title).font(.system(size: 12, weight: .medium)).lineLimit(1)
                if !item.artist.isEmpty {
                    Text(item.artist).font(.system(size: 10.5)).foregroundStyle(.secondary).lineLimit(1)
                }
            }.frame(maxWidth: .infinity, alignment: .leading)
            if canPlay {
                Button(action: play) {
                    Image(systemName: "play.fill").font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.85))
                        .frame(width: 28, height: 28).contentShape(Circle())
                }
                // The row already lights; the button only lifts.
                .buttonStyle(NotchButtonStyle(cornerRadius: 14, highlights: false))
                .disabled(!playable)
                .opacity(lit ? 1 : 0)
                .help(playNow).accessibilityLabel("\(playNow): \(item.title)")
            }
        }
        .padding(.vertical, 4)
        .padding(.horizontal, Self.inset)
        .background {
            // The island's control fill, as its pills and buttons have.
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(.white.opacity(lit ? 0.08 : 0))
        }
        .animation(.easeOut(duration: 0.12), value: lit)
        .contentShape(Rectangle())
        .onHover { hovered = $0 }
        .onTapGesture(count: 2) { if canPlay && playable { play() } }
        .accessibilityAction(named: playNow) { if canPlay && playable { play() } }
    }
}
