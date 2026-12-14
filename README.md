# 黑胶 MusicPlayer

iOS 音乐播放器（SwiftUI，iOS 17+，iPhone 竖屏）。**Fathom Veil** 设计（规范见
仓库根目录 `DESIGN.md`，Token 在 `Sources/Design/DesignTokens.swift`）：一片深海蓝
渐变地面、白色半透明面纱卡片、白色圆体字，没有强调色——白色就是强调。
播放时唱片转、唱针落；底栏是扁平深蓝条（首页 / 队列 / 统计 / 设置 + 圆搜索钮，
长按搜索钮或在设置页打开快捷动作；本地唱片架从首页卡片进入）。

**打开就有歌：今日推荐不用登录；一个搜索框搜全部曲库，自动挑音质最好的那个播，不用你选。**

- **首页今日推荐**：推荐歌单、热歌榜、新歌速递、QQ 热歌榜、酷狗 TOP500，
  全部免登录接口，打开就有音乐；每块独立加载，上次结果缓存秒开
- **播放页双样式**：胶片（黑胶唱片 + 唱针，封面氛围透进深海蓝地面）⇄
  全屏动态海报（封面填满、慢速 Ken Burns 推近漂移，控件压暗罩），
  左下角按钮切换并记住选择；播放器是圆角卡片式 sheet
- **滚动歌词**：播放页点唱片或歌词键切换，同步滚动、点行跳转，
  外语歌带翻译（QQ / 网易云 / 酷狗免登录歌词源），两种样式下都能看
- **封面氛围背景**：封面重模糊后以面纱方式透进蓝地面，光晕染封面主色，
  MiniPlayer 圆角面纱卡淡染呼应；无封面或降低透明度时是纯地面
- **灵动岛 / 锁屏**：Live Activity 显示歌名、状态和自走进度，
  不用 App Group，免费证书签名也能用
- **本地音乐**：文件 App / iTunes 共享导入，Documents/Music 直接可读
- **免费在线音乐**：Audius（免 key）、Jamendo（免费 client_id）、Internet Archive（公共领域）
- **QQ / 网易云 / 酷狗**：扫码登录会员账号（设置 → 账号），统一搜索自动选源；
  QQ 128k、320k 直接流播，FLAC / Hi-Res 下载后**本地解密 QMC2** 再播
- **听歌统计**：累计时长、播放次数、最常听的歌和歌手
- **适配**：SE 到 Pro Max 全尺寸等比缩放（唱片直径 = min(屏宽×0.82, 屏高×0.42)），
  Dynamic Type 全支持，触控目标 ≥44pt，VoiceOver 可完整操作播放控制
- **优化**：封面图内存缓存 + 按显示尺寸降采样解码；搜索历史 + 输入防抖；
  电话/Siri 打断自动暂停续播，耳机拔出暂停；锁屏封面与耳机线控完整；
  随机整轮不重复、删当前曲/播完重播等队列边界处理

## 构建（在你手机上装）

工程用 XcodeGen 生成，`.github` 里的 Action 出无签名 IPA，再用小白签名装。

```bash
# 本地有 Xcode 的话
brew install xcodegen
xcodegen generate
open MusicPlayer.xcodeproj
```

云端：把整个目录推到 GitHub（**必须带 `.github` 文件夹**）→ Actions → `Build unsigned IPA` → Run workflow → 下载 `MusicPlayer-ipa` 产物 → 小白签名安装。推到 main 也会自动构建。

## 账号怎么登

设置 → 账号 → 对应平台「扫码登录」，用手机 App 扫一扫确认即可，登录只存在这台手机上。

扫码登不上时可手动粘贴 Cookie 兜底（设置 → 账号 → 手动 Cookie）。QQ 的抓法：
电脑开 y.qq.com 登录 → F12 Network → 任一 `musicu.fcg` 请求 → 复制 Request Headers 的 Cookie：

```
uin=o0123456789; qm_keyst=Q_H_L_...; qqmusic_key=Q_H_L_...
```

- `qm_keyst` 决定会员权限，`uin` 必须同一账号
- 手机：Stream / Charles 抓 QQ 音乐 App 的 `musicu.fcg`

搜索框粘贴 QQ 歌单链接（`https://y.qq.com/n/ryqq/playlist/8736574839`）可直接载入歌单。

## 音质与加密的实际边界

| 档位 | filename 前缀 | 容器 | 处理方式 |
|---|---|---|---|
| 128k | M500 | mp3 | 直接流播（带 Referer） |
| 320k | M800 | mp3 | 直接流播 |
| FLAC | F000 | flac | **QMC2 加密** → 整曲下载 → 本地解密 |
| Hi-Res | RS01 | flac | 同上 |

解密实现见 `Sources/Services/QQ/QMCDecryptor.swift`，覆盖：

- **QMC1**（`.qmc0/.qmc3/.qmcflac/.qmcogg`）：128 字节轮转表 XOR，`0x8000` 边界自跳
- **QMC2**（`.mflac/.mgg`，QTag / V1 footer）：ekey → base64 → 可选 EncV2 双层 TC-TEA → `header(8B) + body` 再 TC-TEA → 128~N bit key
  - key ≤ 300 字节走 Map 密码（`mask[i] = rot(key[(o²+71214) % n], (idx+4)&7)`，`o = i % 0x7FFF`）
  - key > 300 字节走 RC4 变体（`0x80` 头段 + `0x1400` 分段重置）
- **musicex** footer：文件里没有 ekey，走 `music.vkey.GetEVkey` 现取

解密后按魔数嗅探真实格式（`fLaC` / `OggS` / `ID3` / `ftyp`），落到 `Caches/QQMedia/<mid>_<quality>.flac`，再交给 AVPlayer。

## 接口清单（`QQMusicAPI.swift`）

| 用途 | module / method |
|---|---|
| 搜索 | `music.search.SearchCgiService` / `DoSearchForQQMusicMobile` |
| 歌单 | `music.playlist.PlaylistInfoServer` / `GetPlaylistDetail` |
| 我的歌单 | `music.musichallSongListServer` / `GetSongListBriefInfo` |
| 播放地址 | `music.vkey.GetVkey` / `UrlGetVkey`（`platform: 20`） |
| 加密文件 ekey | `music.vkey.GetEVkey` / `CgiGetEVkey` |

统一入口 `https://u6.y.qq.com/cgi-bin/musicu.fcg`，`comm` 里带 `uin / g_tk=5381 / platform=yqq.json`，`filename` 必须与音质前缀匹配。

## 目录

```
Sources/
  App/            MusicPlayerApp, RootView（四 tab + 圆搜索钮底栏 + MiniPlayer）
  Config/         AppConfig（cookie / 音质 / guid）, QQQuality
  Design/         DesignTokens（Fathom Veil Token，规范见根目录 DESIGN.md）,
                  Theme（面纱组件/唱片）, LiquidGlassTabBar（扁平深蓝底栏+抽屉）,
                  MicroControls（形变播放键/爱心/鼓轮计数）, AuroraShimmerText（冰蓝流光字）,
                  CoverColor（封面主色 + 氛围背景）, ArtworkImage（封面缓存/降采样）
  Models/         Track, Playlist, AppError
  Services/
    LocalLibrary / UnifiedSearch / StreamResolver / Favorites / ListeningStats
    HomeService（首页免登录数据 + 缓存）, LyricsService（LRC 解析 + 三源歌词）
    Free/         AudiusClient, JamendoClient, ArchiveClient
    QQ/           QQMusicAPI, QQMediaLoader, QMCDecryptor, QQQRLogin
    NetEase/      NetEaseAPI, NetEaseQRLogin
    Kugou/        KugouAPI, KugouQRLogin
  Playback/       PlayerEngine（AVPlayer + 锁屏 + 远程控制）, HeaderInjector,
                  LiveActivityManager（灵动岛同步）
  Shared/         NowPlayingActivityAttributes（App 与扩展共享模型）
  Views/          Home / PlaylistDetail / Library / Search / Queue / Stats /
                  NowPlaying / Lyrics / Settings / QRLogin / TrackRow
WidgetExtension/  MusicPlayerWidgets（灵动岛 + 锁屏 Live Activity）
.github/workflows/build-ipa.yml
```

`HeaderInjector` 解决 AVPlayer 不能改 header 的问题：把 URL 换成 `dshmedia://` 自定义 scheme，在 `AVAssetResourceLoaderDelegate` 里还原成 https 并补 `Referer: https://y.qq.com/`，支持 Range 请求，所以 mp3 拖动进度条没问题。

## 版本

- **2.5.0** Fathom Veil 全面改版（DESIGN.md + 统一 Token）：深海蓝地面、面纱卡片、
  白圆体字、无强调色；播放页双样式（胶片 ⇄ 全屏动态海报）+ 圆角 sheet；
  底栏四 tab + 圆搜索钮（本地进首页卡片，快捷动作长按搜索钮/设置页）；
  封面缓存降采样、搜索历史防抖、打断/耳机拔出处理、锁屏封面
- **2.4.0** 像个真正的 App：首页今日推荐（免登录推荐歌单/热歌榜/新歌速递/
  QQ 热歌榜/酷狗 TOP500）、滚动同步歌词（带翻译）、封面氛围背景、
  灵动岛 + 锁屏 Live Activity；QQ/网易云歌曲补封面
- **2.3.0** 适配与质量：唱片/唱针/光晕全尺寸等比缩放、底栏高度由布局宽度派生（去掉 UIScreen 硬读）、
  Dynamic Type 全支持、触控目标 ≥44pt、VoiceOver 全覆盖、液态玻璃拆文件
- **2.2.0** 统一搜索 + QQ/网易云/酷狗扫码登录、微形变控件、液态玻璃底栏、极光流光字
- **2.0** 黑胶 redesign
- **1.x** 本地 + 免费源 + QQ QMC 解密 + CI 无签名 IPA

## 已知限制

- 接口是非官方的，平台改字段这套就得跟着改；`errtype: 104003` = vkey 拿不到（cookie 过期 / 不是会员 / 该音质没买）
- 单曲版权受限的歌，任何档位都拿不到 purl
- 解密只在本地做，缓存可一键清空
- 仅 iPhone 竖屏（设计取向，未做 iPad/横屏）
