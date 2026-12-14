# MusicPlayer

iOS 音乐播放器（SwiftUI，iOS 17+）。三件事一次做齐：

1. **本地音乐**：文件 App / iTunes 共享导入，Documents/Music 直接可读
2. **免费在线音乐**：Audius（免 key）、Jamendo（免费 client_id）、Internet Archive（公共领域）
3. **QQ 音乐**：会员 Cookie 登录 → 歌单 / 搜索 → 128k、320k 直接流播，FLAC / Hi-Res 下载后**本地解密 QMC2** 再播

## 构建（在你手机上装）

工程用 XcodeGen 生成，`.github` 里的 Action 出无签名 IPA，再用小白签名装。

```bash
# 本地有 Xcode 的话
brew install xcodegen
xcodegen generate
open MusicPlayer.xcodeproj
```

云端：把整个目录推到 GitHub（**必须带 `.github` 文件夹**）→ Actions → `Build unsigned IPA` → Run workflow → 下载 `MusicPlayer-ipa` 产物 → 小白签名安装。

## QQ 音乐怎么用

设置里粘一整段 Cookie：

```
uin=o0123456789; qm_keyst=Q_H_L_...; qqmusic_key=Q_H_L_...
```

- `qm_keyst` 决定会员权限，`uin` 必须同一账号
- 抓法：电脑开 y.qq.com 登录 → F12 Network → 任一 `musicu.fcg` 请求 → 复制 Request Headers 的 Cookie
- 手机：Stream / Charles 抓 QQ 音乐 App 的 `musicu.fcg`

然后「QQ 音乐」页：粘歌单链接（`https://y.qq.com/n/ryqq/playlist/8736574839`）或直接搜歌。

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
  App/            MusicPlayerApp, RootView, MiniPlayer
  Config/         AppConfig（cookie / 音质 / guid）, QQQuality
  Models/         Track, AppError
  Services/
    LocalLibrary.swift
    StreamResolver.swift
    Free/         AudiusClient, JamendoClient, ArchiveClient
    QQ/           QQMusicAPI, QQMediaLoader, QMCDecryptor
  Playback/       PlayerEngine（AVPlayer + 锁屏 + 远程控制）, HeaderInjector
  Views/          Library / Search / QQ / Queue / NowPlaying / Settings
.github/workflows/build-ipa.yml
```

`HeaderInjector` 解决 AVPlayer 不能改 header 的问题：把 URL 换成 `dshmedia://` 自定义 scheme，在 `AVAssetResourceLoaderDelegate` 里还原成 https 并补 `Referer: https://y.qq.com/`，支持 Range 请求，所以 mp3 拖动进度条没问题。

## 已知限制

- 接口是非官方的，QQ 改字段这套就得跟着改；`errtype: 104003` = vkey 拿不到（cookie 过期 / 不是会员 / 该音质没买）
- 单曲版权受限的歌，任何档位都拿不到 purl
- 解密只在本地做，缓存可一键清空
