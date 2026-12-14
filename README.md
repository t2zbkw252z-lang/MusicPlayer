# 黑胶 MusicPlayer

iOS 音乐播放器（SwiftUI，iOS 17+，iPhone 竖屏）。雾灰桌面 + 黑色唱片 + 一抹树莓红：
播放时唱片转、唱针落，底栏是 Metal 折射的液态玻璃。

**打开就有歌：今日推荐不用登录；一个搜索框搜全部曲库，自动挑音质最好的那个播，不用你选。**

- **首页今日推荐**：推荐歌单、热歌榜、新歌速递、QQ 热歌榜、酷狗 TOP500，
  全部免登录接口，打开就有音乐；每块独立加载，上次结果缓存秒开
- **滚动歌词**：播放页点唱片或歌词键切换，同步滚动、点行跳转，
  外语歌带翻译（QQ / 网易云 / 酷狗免登录歌词源）
- **澄澈丝绸背景**：播放页/歌词页是浅蓝白丝绸光泽，封面主色只做极淡色晕，
  MiniPlayer 淡染呼应；降低透明度时只留基础渐变
- **灵动岛 / 锁屏**：Live Activity 显示歌名、状态和自走进度，
  不用 App Group，免费证书签名也能用
- **本地音乐**：文件 App / iTunes 共享导入，Documents/Music 直接可读
- **免费在线音乐**：Audius（免 key）、Jamendo（免费 client_id）、Internet Archive（公共领域）
- **QQ / 网易云 / 酷狗**：扫码登录会员账号（设置 → 账号），统一搜索自动选源；
  QQ 128k、320k 直接流播，FLAC / Hi-Res 下载后**本地解密 QMC2** 再播
- **听歌统计**：累计时长、播放次数、最常听的歌和歌手
- **适配**：SE 到 Pro Max 全尺寸等比缩放（唱片直径 = min(屏宽×0.82, 屏高×0.42)），
  Dynamic Type 全支持，触控目标 ≥44pt，VoiceOver 可完整操作播放控制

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
  App/            MusicPlayerApp, RootView（液态玻璃底栏 + MiniPlayer）
  Config/         AppConfig（cookie / 音质 / guid）, QQQuality
  Design/         Theme（黑胶 token）, LiquidGlassTabBar + GlassLayout/Engine/Renderer,
                  MicroControls（形变播放键/爱心/鼓轮计数）, AuroraShimmerText（极光流光字）,
                  CoverColor（封面主色提取 + 氛围背景）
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

- **2.4.10** 播放页加播放顺序（排序）钮：图标+小字标注，点按循环
  列表循环→随机→单曲循环→顺序播放，与队列页随机/循环钮同状态源同步，
  右侧对称加队列钮；底部双胶囊借鉴 QQ 音乐：迷你播放栏与底栏上下两条
  全宽毛玻璃胶囊（边距 12），搜索并入底栏成第五项（长按搜索开旧抽屉），
  选中玫红+透镜底，深浅模式适配
- **2.4.9** 修歌单卡形变落点错位：hero 落点改用详情头部封面
  槽位上报的真实 frame，不再硬编码坐标（安全区变化后必然错位）；
  骨架行改与真实行同几何同色系的封面块+文字条占位；
  形变底色更快拉满、详情标题延后淡入，不与首页标题叠影；
  落定后不透明度/偏移取整，列表滚动无残余重影
- **2.4.8** 歌单卡流态形变治卡顿：形变层隔离为独立子视图，
  逐帧状态不再重算整个首页；引擎同帧步进去掉一帧滞后；
  打开期间曲目列表延迟挂载（骨架占位，落定后全量），
  数据中途到达不再跳版；hero 封面固定基准尺寸只做缩放变换、
  形变期间不画阴影、直接取缓存图；落定后隐藏首页停逐帧渲染。
  播放页爱心点赞加红心粒子喷射（扇形向上喷红心与圆点，
  配合 pop 与滚轮计数，取消喜欢不喷，Reduce Motion 不喷）。
  播放栏与底栏借鉴 QQ 音乐改进：播放栏改白/深毛玻璃胶囊，
  方形封面（播放时均衡器小柱）+ 歌名/歌手 +
  上一首/播放/下一首/队列四键深色图标；底栏玻璃更干净，
  选中纯玫红、未选中深灰；首页与各页标题顶部留白加大
- **2.4.7** 修状态栏重影：画布背景改走 .background 不再撑满屏，
  各页内容回到 safe area 内，日期/大标题不与时间、灵动岛重叠，
  顶部加画布色渐变遮罩，滚动收口不叠影；统计页加微型柱状图：
  7/30/90 天切换、按来源堆叠、点按拖动出数值气泡，
  按日记录从本版起真实累积（今日已听种子导入），不造历史数据
- **2.4.6** 极光流光文字：搜索页空状态「想听什么？」与首页「今日推荐」
  大标题字形电蓝出生、冷却经紫→玫瑰→琥珀落定，棱镜光带周期扫过，
  手指划过重新点燃（Reduce Motion 静止渐变）；液态融合搜索栏：
  紧凑胶囊（放大镜圆 + 提示胶囊）点按后搜索体液态漫过、提示体凝成
  取消圆钮，失焦/取消液态收回，实时搜索不变（每字出歌、防抖 0.25s）；
  修复随机播放点最后一首时队列切片越界，时长 KVO/异步加载显式类型
- **2.4.5** 歌单详情流态形变修干净：不透明底先行、首页不透出不叠影，
  hero 落点与头部封面严格对齐；搜索输入即搜（防抖 0.25s、旧结果
  不覆盖新输入、搜索中保留旧列表），键盘弹起空状态收紧不被底栏压；
  播放总时长以实际播放流为准（换源候选时长 + 流 duration 校正），
  旧曲目进度不再串到新歌；点歌队列顺序与列表一致、从所点曲目播
  （随机只打乱其后部分）；播放页/歌词页背景叠加 Metal 流体动态层
  （封面色系、随系统明暗、切歌平滑过渡并泛起涟漪，不抢触摸，
  Reduce Motion 静止一帧）
- **2.4.4** 去掉火焰「播放全部」按钮，首页榜单统一树莓红 pill；
  播放失败自动降质与跨平台换源：网易云 exhigh → higher → standard，
  酷狗普通 hash 优先、QQ 逐档降级；本平台拿不到完整地址时按歌名+歌手
  并行搜其它平台同名同歌手版本（时长接近优先）竞速取址，界面保留原曲
  信息并小字提示「已换源播放」；队列连播单曲失败自动跳下一首，
  全部平台都播不了才提示。只用各平台自己公开可播地址，不做 VIP 破解
- **2.4.3** 火焰「播放全部」按钮放大到 196×58，改为热歌榜标题下方
  单独一行靠右摆放，上方留白让火焰舒展溢出；修复歌单卡流态形变
  （关闭动画不跑、起点 frame 过期、hero 闪占位、详情底部被底栏遮挡）；
  播放页/歌词页丝绸背景随歌变色（封面主色色系 + 歌曲种子纹理）、
  随系统外观变明暗（深色模式深色丝绸 + 浅色字）
- **2.4.2** 首页热歌榜「播放全部」换熔岩火焰粒子按钮（Metal 实时渲染，
  透明底、离屏暂停、Reduce Motion 静态帧）；播放框贴近底栏；
  播放页左对齐排版（标题行爱心/喜欢数、单行当前歌词、歌词入口胶囊），
  丝绸背景加强（渐变对比 + 斜向高光带），歌词页间距收紧；
  播放/暂停形变与点赞 pop + 鼓轮计数（微形变控件，Reduce Motion 降级）；
  推荐歌单卡封面流态形变到歌单详情头部（手写弹簧引擎，返回反向）
- **2.4.1** 播放页/歌词页背景改澄澈透明丝绸光泽（文字控件转深色）；
  底栏去掉本地/搜索 tab，右下圆钮改搜索（长按打开快捷动作抽屉），
  本地入口挪到首页；封面内存缓存，搜索输入防抖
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

<!-- ci retrigger 2026-12-14 -->
<!-- ci retrigger 2 -->
