import SwiftUI

/// 统一搜索：一个框搜全部曲库，自动挑最佳音源，用户不用选
struct SearchView: View {
    @EnvironmentObject private var player: PlayerEngine
    @State private var query = ""
    @State private var results: [Track] = []
    @State private var loading = false
    @State private var message: String?
    @State private var searched = false
    @State private var lastRunQuery = ""

    @ScaledMetric(relativeTo: .subheadline) private var fieldFontSize: CGFloat = 15
    @ScaledMetric(relativeTo: .footnote) private var messageFontSize: CGFloat = 13
    @ScaledMetric(relativeTo: .largeTitle) private var heroFontSize: CGFloat = 34

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "搜索", subtitle: subtitle)

            // 搜索框：高度恒定 52，清除键触控区 44×44，出现/消失不跳动
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.ink3)
                    .accessibilityHidden(true)
                TextField("歌名 / 歌手，想听什么搜什么", text: $query)
                    .font(.system(size: fieldFontSize))
                    .foregroundStyle(Theme.ink)
                    .submitLabel(.search)
                    .onSubmit(run)
                if loading {
                    ProgressView()
                        .tint(Theme.accent)
                        .scaleEffect(0.85)
                        .frame(width: Theme.minTouch, height: Theme.minTouch)
                } else if !query.isEmpty {
                    Button {
                        query = ""
                        lastRunQuery = ""
                        results = []
                        searched = false
                        message = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(Theme.ink3)
                            .frame(width: Theme.minTouch, height: Theme.minTouch)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("清除搜索")
                }
            }
            .padding(.leading, 16)
            .padding(.trailing, 4)
            .padding(.vertical, 4)
            .frame(minHeight: 52)
            .background(Theme.panelRaised, in: Capsule())
            .overlay(Capsule().stroke(Theme.hairline, lineWidth: 1))
            .shadow(color: .black.opacity(0.05), radius: 10, y: 4)
            .padding(.horizontal, Theme.pagePadding)

            if let message {
                Text(message)
                    .font(.system(size: messageFontSize, weight: .medium))
                    .foregroundStyle(Theme.accent)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
            }

            if results.isEmpty && !loading {
                ScrollView {
                    VStack(spacing: 4) {
                        AuroraShimmerText(text: searched ? "没找到" : "想听什么？",
                                          fontSize: heroFontSize)
                            .padding(.top, 30)
                        EmptyStateView(
                        title: searched ? "没找到" : "淘一张唱片",
                        message: searched
                            ? "换个关键词试试"
                            : "搜歌名或歌手，全部曲库一起找\n每首自动挑音质最好的那个播"
                        )
                    }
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
        .task(id: query) {
            let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !q.isEmpty, q != lastRunQuery else { return }
            try? await Task.sleep(nanoseconds: 600_000_000)
            guard !Task.isCancelled else { return }
            run()
        }
    }

    /// 输入防抖在 body 的 task 里（见下方修饰符）
    private var subtitle: String {
        var logged: [String] = []
        if AppConfig.qqLoggedIn { logged.append("QQ") }
        if AppConfig.neteaseLoggedIn { logged.append("网易云") }
        if AppConfig.kugouLoggedIn { logged.append("酷狗") }
        if logged.isEmpty {
            return "全部曲库一起搜 · 设置里登录账号拿会员音质"
        }
        return "全部曲库一起搜 · 已登录 \(logged.joined(separator: "、"))"
    }

    private func run() {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        lastRunQuery = q
        loading = true
        message = nil
        Task { @MainActor in
            // 粘贴 QQ 歌单链接时直接载入歌单
            if q.contains("y.qq.com") || q.contains("disstid="),
               let id = QQMusicAPI.playlistID(from: q) {
                do {
                    results = try await QQMusicAPI.shared.playlist(disstid: id)
                    searched = true
                    loading = false
                    if results.isEmpty { message = "歌单为空或私密" }
                    return
                } catch {
                    message = error.localizedDescription
                }
            }
            results = await UnifiedSearch.search(q)
            searched = true
            loading = false
            if results.isEmpty { message = "没有结果，换个关键词试试" }
        }
    }
}
