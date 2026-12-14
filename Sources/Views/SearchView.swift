import SwiftUI

enum SearchSource: String, CaseIterable, Identifiable {
    case audius, jamendo, archive

    var id: String { rawValue }

    var title: String {
        switch self {
        case .audius: return "Audius"
        case .jamendo: return "Jamendo"
        case .archive: return "Archive"
        }
    }

    var placeholder: String {
        switch self {
        case .audius: return "搜 Audius，无需 key"
        case .jamendo: return "搜 Jamendo，需要 client_id"
        case .archive: return "搜 Internet Archive"
        }
    }

    var hint: String {
        switch self {
        case .audius: return "免 key 直连，独立音乐人曲库"
        case .jamendo: return "在设置里填 client_id 后可用"
        case .archive: return "公共领域老唱片与现场录音"
        }
    }
}

struct SearchView: View {
    @EnvironmentObject private var player: PlayerEngine
    @State private var source: SearchSource = .audius
    @State private var query = ""
    @State private var results: [Track] = []
    @State private var loading = false
    @State private var message: String?

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "在线", subtitle: "免费曲库 · \(source.hint)")

            // 来源切换
            HStack(spacing: 4) {
                ForEach(SearchSource.allCases) { item in
                    Button {
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                            source = item
                        }
                    } label: {
                        Text(item.title)
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundStyle(source == item ? Theme.onAccent : Theme.ink2)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .background(source == item ? Theme.accent : Color.clear, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(4)
            .background(Theme.panel, in: Capsule())
            .overlay(Capsule().stroke(Theme.hairline, lineWidth: 1))
            .padding(.horizontal, 16)

            // 搜索框
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.ink3)
                TextField(source.placeholder, text: $query)
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.ink)
                    .submitLabel(.search)
                    .onSubmit(run)
                if loading {
                    ProgressView().tint(Theme.accent).scaleEffect(0.85)
                } else if !query.isEmpty {
                    Button {
                        query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(Theme.ink3)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .background(Theme.panelRaised, in: Capsule())
            .overlay(Capsule().stroke(Theme.hairline, lineWidth: 1))
            .shadow(color: .black.opacity(0.05), radius: 10, y: 4)
            .padding(.horizontal, 16)
            .padding(.top, 12)

            if let message {
                Text(message)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.accent)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
            }

            if results.isEmpty && !loading {
                ScrollView {
                    EmptyStateView(
                        title: "淘一张唱片",
                        message: "Audius 免 key 直连\nJamendo 填 client_id\nArchive 公共领域音频"
                    )
                    .padding(.top, 26)
                }
            } else {
                List(results) { track in
                    Button {
                        player.play(track, in: results)
                    } label: {
                        TrackRow(
                            track: track,
                            isCurrent: player.current?.id == track.id,
                            isPlaying: player.isPlaying
                        )
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 5, leading: 16, bottom: 5, trailing: 16))
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .padding(.top, 8)
            }
        }
    }

    private func run() {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        loading = true
        message = nil
        Task { @MainActor in
            do {
                let list: [Track]
                switch source {
                case .audius: list = try await AudiusClient.shared.search(q)
                case .jamendo: list = try await JamendoClient.shared.search(q)
                case .archive: list = try await ArchiveClient.shared.search(q)
                }
                results = list
                loading = false
                if list.isEmpty { message = "没有结果，换个关键词试试" }
            } catch {
                loading = false
                message = error.localizedDescription
            }
        }
    }
}
