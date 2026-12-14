import Foundation

/// 一次成功取址的结果。candidate 可能是同歌的其它平台版本；
/// PlayerEngine 仍展示用户点选的原曲信息，只用 candidate 的播放地址。
struct ResolvedStream: Sendable {
    let source: StreamSource
    let candidate: Track
    let switchedSource: Bool
}

enum StreamResolver {
    /// 解析播放地址：
    /// 1. 先试原平台（各平台内部自动降音质）；
    /// 2. 再试统一搜索已合并的 alternates；
    /// 3. 仍拿不到时，按歌名+歌手并行搜其它平台，匹配同名同歌手版本后竞速取址。
    /// 全程只用各平台自己公开可播的地址（已有登录态则照常带登录态），
    /// 不做 VIP 破解、伪造会员或第三方解析。
    static func resolve(
        _ track: Track,
        quality: QQQuality,
        excluding excludedIDs: Set<String> = []
    ) async throws -> ResolvedStream {
        var triedIDs = excludedIDs

        for candidate in flattenedCandidates(track)
        where !triedIDs.contains(candidate.id) {
            triedIDs.insert(candidate.id)
            do {
                return try await resolveCandidate(
                    candidate,
                    original: track,
                    quality: quality
                )
            } catch {
                if Task.isCancelled { throw CancellationError() }
                continue
            }
        }

        let crossCandidates = await crossSourceCandidates(
            for: track,
            excluding: triedIDs
        )
        if Task.isCancelled { throw CancellationError() }
        if let resolved = await firstSuccessful(
            crossCandidates,
            original: track,
            quality: quality
        ) {
            return resolved
        }

        throw AppError("这首歌各平台都需会员/无版权，换一首试试")
    }

    // MARK: - 候选解析

    private static func flattenedCandidates(_ track: Track) -> [Track] {
        var result: [Track] = []
        var seen: Set<String> = []

        func append(_ candidate: Track) {
            if seen.insert(candidate.id).inserted {
                result.append(candidate)
            }
        }

        append(track)
        for alternate in track.alternates ?? [] {
            append(alternate)
            // 酷狗同一首歌的低音质 hash 存在 alternate 的 alternates 里，
            // 一并展开，VIP 高音质 hash 拿不到时可降到普通 hash。
            for nested in alternate.alternates ?? [] {
                append(nested)
            }
        }
        return result
    }

    private static func resolveCandidate(
        _ candidate: Track,
        original: Track,
        quality: QQQuality
    ) async throws -> ResolvedStream {
        let switched = candidate.source != original.source
        let effectiveQuality = effectiveQuality(
            candidate: candidate,
            original: original,
            selected: quality,
            switchedSource: switched
        )
        // QQ 加密音质要整曲下载解密，给足时间；其余取址短超时，
        // 避免某个平台卡住时用户长时间等不到换源。
        let timeout: TimeInterval =
            candidate.source == .qq && !switched && effectiveQuality.encrypted
            ? 45 : 6
        let source = try await withTimeout(seconds: timeout) {
            try await resolveOne(
                candidate,
                original: original,
                quality: effectiveQuality
            )
        }
        return ResolvedStream(
            source: source,
            candidate: candidate,
            switchedSource: switched
        )
    }

    private static func effectiveQuality(
        candidate: Track,
        original: Track,
        selected: QQQuality,
        switchedSource: Bool
    ) -> QQQuality {
        guard candidate.source == .qq else { return selected }
        // 换源到 QQ 时优先能直接流播的 320k（失败还会降 128k），
        // 不走 FLAC 整曲下载解密，换源更快也更稳。
        if switchedSource && selected.encrypted {
            return .mp3_320
        }
        return selected
    }

    private static func resolveOne(
        _ track: Track,
        original: Track,
        quality: QQQuality
    ) async throws -> StreamSource {
        switch track.source {
        case .local:
            guard let name = track.localFileName,
                  let url = LocalLibrary.shared.url(for: name) else {
                throw AppError("本地文件已不存在")
            }
            return .local(url)

        case .audius, .jamendo:
            guard let url = track.streamURL else {
                throw AppError("缺少音频地址")
            }
            return .remote(url, headers: [:])

        case .archive:
            let url = try await ArchiveClient.shared.audioURL(for: track)
            return .remote(url, headers: [:])

        case .qq:
            return try await QQMediaLoader.shared.resolve(
                track: track,
                quality: quality
            )

        case .netease:
            guard let id = track.neteaseID else {
                throw AppError("网易云歌曲 id 缺失")
            }
            let url = try await NetEaseAPI.shared.playURL(
                id: id,
                expectedDuration: track.duration ?? original.duration
            )
            return .remote(url, headers: ["Referer": "https://music.163.com/"])

        case .kugou:
            guard let hash = track.kugouHash else {
                throw AppError("酷狗歌曲 hash 缺失")
            }
            let url = try await KugouAPI.shared.playURL(
                hash: hash,
                albumID: track.kugouAlbumID,
                expectedDuration: track.duration ?? original.duration
            )
            return .remote(url, headers: ["Referer": "https://www.kugou.com/"])
        }
    }

    /// 多个换源候选并行取址，先成功者胜出，其余取消。
    private static func firstSuccessful(
        _ candidates: [Track],
        original: Track,
        quality: QQQuality
    ) async -> ResolvedStream? {
        guard !candidates.isEmpty else { return nil }
        return await withTaskGroup(of: ResolvedStream?.self) { group in
            for candidate in candidates {
                group.addTask {
                    try? await resolveCandidate(
                        candidate,
                        original: original,
                        quality: quality
                    )
                }
            }
            for await result in group {
                if let result {
                    group.cancelAll()
                    return result
                }
            }
            return nil
        }
    }

    // MARK: - 跨平台搜索与匹配

    private static func crossSourceCandidates(
        for track: Track,
        excluding excludedIDs: Set<String>
    ) async -> [Track] {
        let title = track.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, title != "未知歌曲" else { return [] }

        let artist = firstArtistName(track.artist)
        let keyword = artist.isEmpty ? title : "\(title) \(artist)"
        let platforms = orderedPlatforms(excluding: track.source)

        let groups: [(Int, [Track])] = await withTaskGroup(
            of: (Int, [Track]).self
        ) { group in
            for (index, platform) in platforms.enumerated() {
                group.addTask {
                    (index, await search(platform, keyword: keyword))
                }
            }
            var collected: [(Int, [Track])] = []
            for await item in group {
                collected.append(item)
            }
            return collected.sorted { $0.0 < $1.0 }
        }

        var scored: [(track: Track, score: Int)] = []
        for (platformIndex, candidates) in groups {
            for (rank, candidate) in candidates.enumerated() {
                guard !excludedIDs.contains(candidate.id),
                      let score = matchScore(
                        original: track,
                        candidate: candidate
                      ) else {
                    continue
                }
                // 平台轮换顺序与搜索名次只做轻微排序，匹配度优先。
                let adjusted = score - platformIndex * 4 - min(rank, 10)
                scored.append((candidate, adjusted))
            }
        }
        scored.sort { $0.score > $1.score }

        var result: [Track] = []
        var seenIDs: Set<String> = []
        var countBySource: [Track.Source: Int] = [:]
        for item in scored {
            let candidate = item.track
            guard seenIDs.insert(candidate.id).inserted else { continue }
            let count = countBySource[candidate.source, default: 0]
            guard count < 2 else { continue }
            countBySource[candidate.source] = count + 1
            // 酷狗候选带低音质 hash alternates，一并展开参与竞速。
            result.append(candidate)
            for nested in candidate.alternates ?? [] {
                if seenIDs.insert(nested.id).inserted {
                    result.append(nested)
                }
            }
            if result.count >= 6 { break }
        }
        return Array(result.prefix(6))
    }

    /// 网易云 → QQ → 酷狗轮换，跳过当前平台：
    /// 网易云失败试 QQ、酷狗；QQ 失败试酷狗、网易云；酷狗失败试网易云、QQ。
    private static func orderedPlatforms(
        excluding source: Track.Source
    ) -> [Track.Source] {
        let rotation: [Track.Source] = [.netease, .qq, .kugou]
        guard let index = rotation.firstIndex(of: source) else {
            return rotation
        }
        return (1...2).map { rotation[(index + $0) % rotation.count] }
    }

    private static func search(
        _ platform: Track.Source,
        keyword: String
    ) async -> [Track] {
        do {
            return try await withTimeout(seconds: 4) {
                switch platform {
                case .netease:
                    return try await NetEaseAPI.shared.search(
                        keyword,
                        limit: 12
                    )
                case .qq:
                    return try await QQMusicAPI.shared.search(
                        keyword,
                        limit: 12
                    )
                case .kugou:
                    return try await KugouAPI.shared.search(
                        keyword,
                        limit: 12
                    )
                case .local, .audius, .jamendo, .archive:
                    return []
                }
            }
        } catch {
            return []
        }
    }

    private static func matchScore(
        original: Track,
        candidate: Track
    ) -> Int? {
        guard candidate.source != original.source else { return nil }

        let originalTitle = normalizedTitle(original.title)
        let candidateTitle = normalizedTitle(candidate.title)
        guard !originalTitle.isEmpty, !candidateTitle.isEmpty else {
            return nil
        }

        var score = 0
        if originalTitle == candidateTitle {
            score += 100
        } else if min(originalTitle.count, candidateTitle.count) >= 2,
                  candidateTitle.contains(originalTitle)
                    || originalTitle.contains(candidateTitle) {
            score += 55
        } else {
            return nil
        }

        let originalArtists = artistTokens(original.artist)
        let candidateArtists = artistTokens(candidate.artist)
        if !originalArtists.isEmpty && !candidateArtists.isEmpty {
            guard !originalArtists.isDisjoint(with: candidateArtists) else {
                return nil
            }
            score += originalArtists == candidateArtists ? 45 : 30
        } else {
            score += 5
        }

        if let originalDuration = validDuration(original.duration),
           let candidateDuration = validDuration(candidate.duration) {
            let diff = abs(originalDuration - candidateDuration)
            switch diff {
            case ...3:
                score += 40
            case ...10:
                score += 32
            case ...20:
                score += 14
            case ...30:
                score += 0
            default:
                return nil
            }
        } else {
            score += 8
        }

        // 原曲不是 Live/Remix/伴奏等版本时，候选带这些标记大概率是另一版。
        let markers = ["live", "remix", "dj", "伴奏", "纯音乐", "翻唱", "cover"]
        let originalRaw = original.title.lowercased()
        let candidateRaw = candidate.title.lowercased()
        for marker in markers
        where candidateRaw.contains(marker)
            && !originalRaw.contains(marker) {
            if marker == "伴奏" || marker == "纯音乐" || marker == "翻唱" {
                return nil
            }
            score -= 45
        }

        // 已登录平台更可能拿到完整地址，排序时略优先。
        let loggedIn: Bool
        switch candidate.source {
        case .qq:
            loggedIn = AppConfig.qqLoggedIn
        case .netease:
            loggedIn = AppConfig.neteaseLoggedIn
        case .kugou:
            loggedIn = AppConfig.kugouLoggedIn
        case .local, .audius, .jamendo, .archive:
            loggedIn = false
        }
        if loggedIn {
            score += 12
        }

        return score
    }

    private static func validDuration(
        _ duration: TimeInterval?
    ) -> TimeInterval? {
        guard let duration, duration > 0 else { return nil }
        return duration
    }

    private static func firstArtistName(_ artist: String) -> String {
        let cleaned = artist.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty, cleaned != "未知歌手" else { return "" }
        let first = cleaned
            .components(separatedBy: CharacterSet(charactersIn: "/、,&"))
            .first?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return first == "未知歌手" ? "" : first
    }

    private static func artistTokens(_ artist: String) -> Set<String> {
        var text = artist.lowercased()
        for separator in [" feat. ", " feat ", " featuring ", " with "] {
            text = text.replacingOccurrences(of: separator, with: "/")
        }
        let parts = text.components(
            separatedBy: CharacterSet(charactersIn: "/、,&+×·・|")
        )
        return Set(
            parts
                .map(normalized)
                .filter { !$0.isEmpty && $0 != "未知歌手" }
        )
    }

    /// 去掉歌名里的括号版本标注再比对。用 Unicode 码点判断括号，
    /// 覆盖半角、全角与方头括号。
    private static func normalizedTitle(_ title: String) -> String {
        let opening: Set<UInt32> = [40, 91, 123, 65288, 12304]
        let closing: Set<UInt32> = [41, 93, 125, 65289, 12305]
        var kept = ""
        var depth = 0
        for character in title {
            let scalar = character.unicodeScalars.first?.value ?? 0
            if opening.contains(scalar) {
                depth += 1
                continue
            }
            if closing.contains(scalar) {
                if depth > 0 { depth -= 1 }
                continue
            }
            if depth == 0 {
                kept.append(character)
            }
        }
        let result = normalized(kept)
        return result.isEmpty ? normalized(title) : result
    }

    private static func normalized(_ text: String) -> String {
        let folded = text.folding(
            options: [
                .caseInsensitive,
                .diacriticInsensitive,
                .widthInsensitive,
            ],
            locale: Locale(identifier: "zh_CN")
        )
        return String(folded.filter { $0.isLetter || $0.isNumber })
    }

    // MARK: - 超时

    private static func withTimeout<T: Sendable>(
        seconds: TimeInterval,
        operation: @escaping @Sendable () async throws -> T
    ) async throws -> T {
        try await withThrowingTaskGroup(of: T.self) { group in
            group.addTask {
                try await operation()
            }
            group.addTask {
                try await Task.sleep(
                    nanoseconds: UInt64(seconds * 1_000_000_000)
                )
                throw AppError("取址超时，自动换源")
            }
            guard let result = try await group.next() else {
                throw AppError("取址超时，自动换源")
            }
            group.cancelAll()
            return result
        }
    }
}
