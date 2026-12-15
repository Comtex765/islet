// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

struct NotchQueueView: View {
    /// An overlay scroller's width and a little air.
    static let scrollerRoom: CGFloat = 14
    let playback: NotchPlayback
    @ObservedObject private var service = NotchMusicService.shared
    @ObservedObject private var l10n = L10n.shared
    private var text: NotchMusicExtrasStrings { FeatureStrings.notchMusicExtras(l10n.language) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(text.queue).font(.callout.weight(.semibold))
                Spacer()
                if service.queueLoading || service.queueActionPending { ProgressView().controlSize(.mini) }
                Button { service.refreshQueue() } label: {
                    Image(systemName: "arrow.clockwise").frame(width: 28, height: 28).contentShape(Circle())
                }
                    .buttonStyle(.borderless).disabled(service.queueLoading || service.queueActionPending)
                    .help(text.refresh).accessibilityLabel(text.refresh)
            }
            // Level with the rows' play buttons, which keep clear of the scroller.
            .padding(.trailing, Self.scrollerRoom)
            if service.queueActionFailed {
                Text(text.actionFailed).font(.caption).foregroundStyle(.orange)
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
                // The scroller runs down the edge beside the rows, never over
                // their play buttons.
                .contentMargins(.trailing, Self.scrollerRoom, for: .scrollContent)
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
/// plays it, as its play button does.
private struct QueueRow: View {
    let item: NotchQueueItem
    let artwork: NSImage?
    let canPlay: Bool
    let playable: Bool
    let playNow: String
    let play: () -> Void
    @State private var hovered = false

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
                    Image(systemName: "play.fill").font(.system(size: 10))
                        .frame(width: 24, height: 24).contentShape(Circle())
                }
                .buttonStyle(NotchButtonStyle(cornerRadius: 12))
                .disabled(!playable)
                .help(playNow).accessibilityLabel("\(playNow): \(item.title)")
            }
        }
        .padding(.vertical, 4)
        // The play button stays level with the refresh button above.
        .padding(.horizontal, 2)
        .background {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(.white.opacity(hovered && canPlay && playable ? 0.07 : 0))
        }
        .contentShape(Rectangle())
        .onHover { hovered = $0 }
        .onTapGesture(count: 2) { if canPlay && playable { play() } }
        .accessibilityAction(named: playNow) { if canPlay && playable { play() } }
    }
}
