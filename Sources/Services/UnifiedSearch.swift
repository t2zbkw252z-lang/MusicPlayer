import Foundation

/// 统一搜索：一个搜索框查 QQ / 网易云 / 酷狗 / 免费源，
/// 同名同歌手合并成一首，自动挑最佳音源播放，失败自动换下一个。
/// 用户不需要、也看不到音源选择。
enum UnifiedSearch {
static func search(_ keyword: String) async -> [Track] {
async let qq = try? QQMusicAPI.shared.search(keyword)
async let netease = try? NetEaseAPI.shared.search(keyword)
async let kugou = try? KugouAPI.shared.search(keyword)
async let audius = try? AudiusClient.shared.search(keyword)

let groups: [[Track]] = [
(await qq) ?? [],
(await netease) ?? [],
(await kugou) ?? [],
(await audius) ?? [],
]
return merge(groups)
}

/// 合并去重：按归一化 歌名+歌手 分组，组内按音源优先级排序，
/// 第一名做主音源，其余存 alternates 供失败自动切换。
/// 排序保持各源原始名次的相对顺序（越靠前越相关）。
static func merge(_ groups: [[Track]]) -> [Track] {
var order: [String] = []
var buckets: [String: [(track: Track, rank: Int)]] = [:]
for group in groups {
for (i, track) in group.enumerated() {
let key = normalize(track.title) + "|" + normalize(track.artist)
if buckets[key] == nil { order.append(key)}
buckets[key, default: []].append((track, i))
}
}
// 按各组最佳名次排序，相关性高的在前
let sortedKeys = order.sorted {
(buckets[$0]?.map(\.rank).min() ?? 999) < (buckets[$1]?.map(\.rank).min() ?? 999)
}
return sortedKeys.compactMap { key -> Track? in
guard let items = buckets[key],!items.isEmpty else { return nil}
let ranked = items.sorted { score($0.track) > score($1.track)}
var primary = ranked[0].track
// 封面/专辑/时长缺失时从其他源补
if primary.artworkURL == nil {
primary.artworkURL = ranked.compactMap(\.track.artworkURL).first
}
if primary.album == nil {
primary.album = ranked.compactMap(\.track.album).first
}
if primary.duration == nil {
primary.duration = ranked.compactMap(\.track.duration).first
}
let alts = ranked.dropFirst().map(\.track)
primary.alternates = alts.isEmpty ? nil: alts
return primary
}
}

/// 音源评分：已登录的账号优先（能拿会员音质），其次源可靠性
static func score(_ track: Track) -> Int {
switch track.source {
case.qq:
return AppConfig.qqLoggedIn ? 100: 60
case.netease:
return AppConfig.neteaseLoggedIn ? 95: 70
case.kugou:
return AppConfig.kugouLoggedIn ? 90: 65
case.audius,.jamendo,.archive:
return 30
case.local:
return 110
}
}

private static func normalize(_ s: String) -> String {
var t = s.lowercased()
// 去掉括号里的版本标注和标点空格，方便跨源匹配
for pair in ["(", ")", "（", "）", "[", "]", ""] {
t = t.replacingOccurrences(of: pair, with: " ")
}
let drop: Set<Character> = [" ", "-", "_", "·", "・", "/", "\\", "'", "\"", ".", ",", "，", "。", "!", "！", "?", "？", ":", "：", "&"]
return String(t.filter {!drop.contains($0)})
}
}
