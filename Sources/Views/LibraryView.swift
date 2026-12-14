import SwiftUI
import UniformTypeIdentifiers

struct LibraryView: View {
    @EnvironmentObject private var player: PlayerEngine
    @ObservedObject private var library = LocalLibrary.shared
    @State private var importing = false

    var body: some View {
        NavigationStack {
            List {
                if library.tracks.isEmpty {
                    Section {
                        VStack(spacing: 10) {
                            Image(systemName: "square.and.arrow.down")
                                .font(.system(size: 30))
                                .foregroundStyle(.secondary)
                            Text("还没有本地音乐")
                                .font(.headline)
                            Text("点右上角「+」从「文件」App 或 iTunes 共享导入，\n也可以把音乐直接拖进 Documents/Music")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 28)
                    }
                } else {
                    Section {
                        ForEach(library.tracks) { track in
                            Button {
                                player.play(track, in: library.tracks)
                            } label: {
                                TrackRow(track: track)
                            }
                            .buttonStyle(.plain)
                        }
                        .onDelete { offsets in
                            for i in offsets { library.delete(library.tracks[i]) }
                        }
                    } header: {
                        Text("共 \(library.tracks.count) 首")
                    }
                }
            }
            .listStyle(.plain)
            .navigationTitle("本地音乐")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        importing = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        library.refresh()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                }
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
}
