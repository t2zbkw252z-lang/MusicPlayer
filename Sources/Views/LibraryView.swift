import SwiftUI
import UniformTypeIdentifiers

struct LibraryView: View {
    @EnvironmentObject private var player: PlayerEngine
    @ObservedObject private var library = LocalLibrary.shared
    @State private var importing = false

    @ScaledMetric(relativeTo: .subheadline) private var importFontSize: CGFloat = 15

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(
                title: "本地",
                subtitle: library.tracks.isEmpty ? "你的唱片架" : "唱片架 · 共 \(library.tracks.count) 首",
                trailing: AnyView(
                    HStack(spacing: 10) {
                        HeaderIconButton(systemImage: "arrow.clockwise", label: "刷新唱片架") {
                            library.refresh()
                        }
                        HeaderIconButton(systemImage: "plus", label: "导入音乐") {
                            importing = true
                        }
                    }
                )
            )

            if library.tracks.isEmpty {
                ScrollView {
                    VStack(spacing: 18) {
                        EmptyStateView(
                            title: "唱片架还是空的",
                            message: "点右上角「+」从「文件」导入音乐，\n也可以把文件拖进 Documents/Music"
                        )
                        Button {
                            importing = true
                        } label: {
                            // 本屏唯一白胶囊：主动作
                            Text("导入音乐")
                                .font(FV.font(FV.TypeSize.button, .medium))
                                .foregroundStyle(FV.onCapsule)
                                .frame(maxWidth: .infinity)
                                .frame(height: FV.primaryCapsuleHeight)
                                .background(FV.capsule, in: Capsule())
                                .padding(.horizontal, FV.Space.textMargin)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.top, 30)
                }
            } else {
                List {
                    ForEach(library.tracks) { track in
                        Button {
                            player.play(track, in: library.tracks)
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
                    .onDelete { offsets in
                        for i in offsets { library.delete(library.tracks[i]) }
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .refreshable { await MainActor.run { library.refresh() } }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .mpImportMusic)) { _ in
            importing = true
        }
        .fileImporter(
            isPresented: $importing,
            allowedContentTypes: [.audio],
            allowsMultipleSelection: true
        ) { result in
            switch result {
            case .success(let urls):
                let n = library.importFiles(urls)
                if n == 0, let err = library.lastError { player.errorMessage = err }
            case .failure(let error):
                player.errorMessage = error.localizedDescription
            }
        }
    }
}
