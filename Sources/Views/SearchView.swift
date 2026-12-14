import SwiftUI
import UIKit

/// 统一搜索：一个框搜全部曲库，自动挑最佳音源，用户不用选
struct SearchView: View {
    @EnvironmentObject private var player: PlayerEngine
    @State private var query = ""
    @State private var results: [Track] = []
    @State private var loading = false
    @State private var message: String?
    @State private var searched = false
    @State private var lastRunQuery = ""
    /// 点键盘「搜索」时 +1，跳过防抖立即搜
    @State private var submitCount = 0
    @State private var handledSubmitCount = 0
    @State private var keyboardVisible = false

    @ScaledMetric(relativeTo: .footnote) private var messageFontSize: CGFloat = 13
    @ScaledMetric(relativeTo: .largeTitle) private var heroFontSize: CGFloat = 34

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "搜索", subtitle: subtitle)

            // 液态融合搜索栏：紧凑胶囊点按液态展开，取消凝成圆钮收回；
            // 实时搜索逻辑不变（query 变化驱动下方 .task）
            GooeySearchBar(query: $query, loading: loading) {
                submitCount += 1
            }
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
                // 空状态不用 ScrollView 撑高：键盘弹起时视口变矮，
                // 内容上移收紧，唱片图不再被播放框/底栏压住
                VStack(spacing: 4) {
                    AuroraShimmerText(text: searched ? "没找到" : "想听什么？",
                                      fontSize: heroFontSize)
                        .padding(.top, keyboardVisible ? 18 : 30)
                    if !keyboardVisible {
                        EmptyStateView(
                            title: searched ? "没找到" : "淘一张唱片",
                            message: searched
                                ? "换个关键词试试"
                                : "搜歌名或歌手，全部曲库一起找\n每首自动挑音质最好的那个播",
                            compact: true
                        )
                    } else if searched {
                        Text("换个关键词试试")
                            .font(.system(size: messageFontSize))
                            .foregroundStyle(Theme.ink2)
                            .padding(.top, 8)
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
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
                .scrollDismissesKeyboard(.interactively)
                .padding(.top, 8)
            }
        }
        .onReceive(NotificationCenter.default.publisher(
            for: UIResponder.keyboardWillShowNotification)) { _ in
            keyboardVisible = true
        }
        .onReceive(NotificationCenter.default.publisher(
            for: UIResponder.keyboardWillHideNotification)) { _ in
            keyboardVisible = false
        }
        // 输入即搜：每输一个字都触发，防抖 0.25s；query 变化自动取消
        // 上一轮 task，旧结果回来先核对仍是当前输入才上屏，不覆盖新结果。
        // 搜索期间保留旧结果列表，新结果到了一次性替换，不闪空。
        .task(id: "\(submitCount)|\(query)") {
            let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
            if q.isEmpty {
                results = []
                searched = false
                message = nil
                loading = false
                lastRunQuery = ""
                return
            }
            let immediate = submitCount != handledSubmitCount
            handledSubmitCount = submitCount
            guard immediate || q != lastRunQuery else { return }
            if !immediate {
                try? await Task.sleep(nanoseconds: 250_000_000)
                guard !Task.isCancelled else { return }
            }
            await performSearch(q)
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

    /// 实际搜索。由 .task(id:) 驱动：输入变化即取消上一轮；
    /// 接口不响应取消时，回来先核对仍是当前输入才上屏。
    @MainActor
    private func performSearch(_ q: String) async {
        lastRunQuery = q
        loading = true
        message = nil
        defer {
            // 只有仍是当前输入的这一轮才关 loading，
            // 被新输入取代的旧轮次不许动状态
            if query.trimmingCharacters(in: .whitespacesAndNewlines) == q {
                loading = false
            }
        }
        // 粘贴 QQ 歌单链接时直接载入歌单
        if q.contains("y.qq.com") || q.contains("disstid="),
           let id = QQMusicAPI.playlistID(from: q) {
            do {
                let list = try await QQMusicAPI.shared.playlist(disstid: id)
                guard !Task.isCancelled,
                      query.trimmingCharacters(in: .whitespacesAndNewlines) == q
                else { return }
                results = list
                searched = true
                if results.isEmpty { message = "歌单为空或私密" }
                return
            } catch {
                guard !Task.isCancelled,
                      query.trimmingCharacters(in: .whitespacesAndNewlines) == q
                else { return }
                message = error.localizedDescription
                return
            }
        }
        let found = await UnifiedSearch.search(q)
        guard !Task.isCancelled,
              query.trimmingCharacters(in: .whitespacesAndNewlines) == q
        else { return }
        results = found
        searched = true
        if results.isEmpty { message = "没有结果，换个关键词试试" }
    }
}
