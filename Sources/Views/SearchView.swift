import SwiftUI

enum SearchSource: String, CaseIterable, Identifiable {
    case audius, jamendo, archive

    var id: String { rawValue }

    var title: String {
        switch self {
        case .audius: return "Audius"
        case .jamendo: return "Jamendo"
        case .archive: return "Archive"
        }
    }

    var placeholder: String {
        switch self {
        case .audius: return "搜 Audius（无需 key）"
        case .jamendo: return "搜 Jamendo（需要 client_id）"
        case .archive: return "搜 Internet Archive"
        }
    }
}

struct SearchView: View {
    @EnvironmentObject private var player: PlayerEngine
    @State private var source: SearchSource = .audius
    @State private var query = ""
    @State private var results: [Track] = []
    @State private var loading = false
    @State private var message: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("来源", selection: $source) {
                    ForEach(SearchSource.allCases) { s in
                        Text(s.title).tag(s)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 14)
                .padding(.top, 8)

                HStack(spacing: 8) {
                    TextField(source.placeholder, text: $query)
                        .textFieldStyle(.roundedBorder)
                        .submitLabel(.search)
                        .onSubmit(run)
                    Button("搜索", action: run)
                        .buttonStyle(.borderedProminent)
                        .disabled(loading)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)

                if let message {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(.orange)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 6)
                }

                if loading {
                    ProgressView().padding(.vertical, 12)
                }

                List(results) { track in
                    Button {
                        player.play(track, in: results)
                    } label: {
                        TrackRow(track: track)
                    }
                    .buttonStyle(.plain)
                }
                .listStyle(.plain)
                .overlay {
                    if results.isEmpty && !loading {
                        ContentUnavailableView(
                            "免费音乐",
                            systemImage: "waveform",
                            description: Text("Audius 免 key 直连；\nJamendo 填 client_id；Archive 公共领域音频")
                        )
                    }
                }
            }
            .navigationTitle("在线音乐")
        }
    }

    private func run() {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        loading = true
        message = nil
        Task { @MainActor in
            do {
                let list: [Track]
                switch source {
                case .audius: list = try await AudiusClient.shared.search(q)
                case .jamendo: list = try await JamendoClient.shared.search(q)
                case .archive: list = try await ArchiveClient.shared.search(q)
                }
                results = list
                loading = false
                if list.isEmpty { message = "没有结果" }
            } catch {
                loading = false
                message = error.localizedDescription
            }
        }
    }
}
