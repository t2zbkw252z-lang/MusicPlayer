import SwiftUI

/// 统一搜索：一个框搜全部曲库，自动挑最佳音源，用户不用选
struct SearchView: View {
    @EnvironmentObject private var player: PlayerEngine
    @State private var query = ""
    @State private var results: [Track] = []
    @State private var loading = false
    @State private var message: String?
    @State private var searched = false
    @State private var history: [String] = []
    @State private var debounceTask: Task<Void, Never>?

    @ScaledMetric(relativeTo: .subheadline) private var fieldFontSize: CGFloat = 15
    @ScaledMetric(relativeTo: .footnote) private var messageFontSize: CGFloat = 13
    @ScaledMetric(relativeTo: .largeTitle) private var heroFontSize: CGFloat = 34

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "搜索", subtitle: subtitle)

            // 搜索框：高度恒定 52，清除键触控区 44×44，出现/消失不跳动
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(FV.textLabel)
                    .accessibilityHidden(true)
                TextField("歌名 / 歌手，想听什么搜什么", text: $query)
                    .font(FV.font(fieldFontSize))
                    .foregroundStyle(FV.text)
                    .tint(FV.text)
                    .submitLabel(.search)
                    .onSubmit(run)
                if loading {
                    ProgressView()
                        .tint(FV.text)
                        .scaleEffect(0.85)
                        .frame(width: Theme.minTouch, height: Theme.minTouch)
                } else if !query.isEmpty {
                    Button {
                        query = ""
                        results = []
                        searched = false
                        message = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(FV.textLabel)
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
            .background(FV.veil, in: Capsule())
            .overlay(Capsule().strokeBorder(FV.chipOutline, lineWidth: 1))
            .padding(.horizontal, FV.Space.cardMargin)

            if query.isEmpty, !history.isEmpty {
                historyRow
            }

            if let message {
                Text(message)
                    .font(FV.font(messageFontSize, .medium))
                    .foregroundStyle(FV.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, FV.Space.textMargin)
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
                    .listRowInsets(EdgeInsets(top: 5, leading: FV.Space.cardMargin, bottom: 5, trailing: FV.Space.cardMargin))
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .padding(.top, 8)
                .refreshable { await MainActor.run { run() } }
            }
        }
        .onAppear {
            history = UserDefaults.standard.stringArray(forKey: "search.history") ?? []
        }
        .onChange(of: query) { _, newValue in
            // 输入防抖：停 600ms 自动搜，不用每次都按回车
            debounceTask?.cancel()
            let q = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !q.isEmpty else {
                results = []
                searched = false
                message = nil
                return
            }
            debounceTask = Task { @MainActor in
                try? await Task.sleep(nanoseconds: 600_000_000)
                if !Task.isCancelled { run() }
            }
        }
    }

    /// 搜索历史 chip 行（玻璃 chip，点按重搜；右侧清除）
    private var historyRow: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                FVKicker(text: "最近搜过")
                Spacer()
                Button("清除") {
                    history = []
                    UserDefaults.standard.removeObject(forKey: "search.history")
                }
                .font(FV.font(FV.TypeSize.body))
                .foregroundStyle(FV.textSecondary)
                .frame(minHeight: FV.minTouch)
                .buttonStyle(.plain)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: FV.Space.sm) {
                    ForEach(history, id: \.self) { word in
                        Button {
                            query = word
                            run()
                        } label: {
                            Text(word)
                                .font(FV.font(FV.TypeSize.chip, .medium))
                                .foregroundStyle(FV.chipIdleText)
                                .padding(.horizontal, 16)
                                .frame(height: FV.chipHeight)
                                .frame(minHeight: FV.minTouch)
                                .background(FV.veil, in: Capsule())
                                .overlay(Capsule().strokeBorder(FV.chipOutline, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .scrollClipDisabled()
        }
        .padding(.horizontal, FV.Space.textMargin)
        .padding(.top, 14)
    }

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
        history = [q] + history.filter { $0 != q }
        history = Array(history.prefix(12))
        UserDefaults.standard.set(history, forKey: "search.history")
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
