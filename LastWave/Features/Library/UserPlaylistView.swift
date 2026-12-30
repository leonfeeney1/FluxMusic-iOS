import SwiftUI

struct UserPlaylistView: View {
    let id: UserPlaylist.ID

    @Environment(AppServices.self) private var services
    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var sort = SongSort.original
    @State private var name = ""
    @State private var isRenaming = false
    @State private var isDeleting = false
    @State private var isScrolled = false
    @State private var showsMix = false
    @State private var mixEnabled = false

    var body: some View {
        if let playlist = services.library.playlists.first(where: { $0.id == id }) {
            list(playlist)
        } else {
            ContentUnavailableView("Playlist Not Found", systemImage: "music.note.list")
                .wavePage()
        }
    }

    private func list(_ playlist: UserPlaylist) -> some View {
        SongList(
            tracks: playlist.tracks,
            sort: sort,
            remove: { services.library.removeTracks(at: $0, from: id) },
            move: { services.library.moveTracks(in: id, fromOffsets: $0, toOffset: $1) },
            playlistMixID: id.uuidString
        ) {
            header(playlist).openRow()
            if playlist.tracks.isEmpty {
                ContentUnavailableView(
                    "No Songs Yet", systemImage: "music.note",
                    description: Text("Choose Add to Playlist from the menu of any song.")
                )
                .openRow()
            }
        }
        .onScrollDistance { distance in
            let isPast = distance > Metrics.detailArtwork
            if isPast != isScrolled { withAnimation(.smooth) { isScrolled = isPast } }
        }
        .wavePage()
        .navigationTitle(playlist.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // The name is already in the header, so the bar shows it only once that has scrolled away.
            ToolbarItem(placement: .principal) {
                Text(playlist.name)
                    .appTextFont(.headline)
                    .lineLimit(1)
                    .opacity(isScrolled ? 1 : 0)
                    .accessibilityHidden(!isScrolled)
            }
            ToolbarItemGroup(placement: .primaryAction) {
                if !playlist.tracks.isEmpty { EditButton() }
                Menu("More", systemImage: "ellipsis") {
                    if !playlist.tracks.isEmpty {
                        Button("Download All", systemImage: "arrow.down.circle") { services.downloads.download(playlist.tracks) }
                        SongSortPicker(sort: $sort, originalName: "Playlist Order")
                    }
                    Button("Playlist Mix…", systemImage: "arrow.triangle.merge") { showsMix = true }
                    Button("Rename…", systemImage: "pencil") {
                        name = playlist.name
                        isRenaming = true
                    }
                    Button("Delete Playlist…", systemImage: "trash", role: .destructive) { isDeleting = true }
                }
                .confirmationDialog("Delete “\(playlist.name)”?", isPresented: $isDeleting, titleVisibility: .visible) {
                    Button("Delete Playlist", role: .destructive) {
                        dismiss()
                        services.library.deletePlaylist(id)
                    }
                }
            }
        }
        .onAppear { mixEnabled = PlaylistMixStore.config(for: id.uuidString).isEnabled }
        .sheet(isPresented: $showsMix, onDismiss: { mixEnabled = PlaylistMixStore.config(for: id.uuidString).isEnabled }) {
            PlaylistMixView(playlistID: id.uuidString, playlistName: playlist.name, tracks: playlist.tracks)
        }
        .playlistNameAlert("Rename Playlist", isPresented: $isRenaming, name: $name, confirm: "Rename", fallback: playlist.name) {
            services.library.renamePlaylist(id, to: $0)
        }
    }

    private func header(_ playlist: UserPlaylist) -> some View {
        let isWide = sizeClass == .regular
        let layout = isWide ? AnyLayout(HStackLayout(spacing: Metrics.sectionGap)) : AnyLayout(VStackLayout(spacing: Metrics.gridGap))
        return layout {
            Artwork(track: playlist.tracks.first, side: Metrics.detailArtwork)
            VStack(alignment: isWide ? .leading : .center, spacing: 4) {
                Text(playlist.name)
                    .waveFont(.display)
                    .accessibilityAddTraits(.isHeader)
                Text(summary(playlist.tracks))
                    .appTextFont(.footnote)
                    .foregroundStyle(Color.waveSecondary)
                if playlist.tracks.count > 1 {
                    Button {
                        mixEnabled.toggle()
                        var config = PlaylistMixStore.config(for: id.uuidString)
                        config.isEnabled = mixEnabled
                        PlaylistMixStore.save(config, for: id.uuidString)
                    } label: {
                        Label(mixEnabled ? "Mix On" : "Mix", systemImage: "slider.horizontal.3")
                            .appTextFont(.subheadline, weight: .semibold)
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .background(mixEnabled ? Color.waveAccent : Color.waveCard, in: .capsule)
                            .foregroundStyle(mixEnabled ? Color.white : Color.primary)
                    }
                    .buttonStyle(.plain)
                    .onLongPressGesture { showsMix = true }
                    .accessibilityHint("Long press to edit transitions")
                }
            }
            .multilineTextAlignment(isWide ? .leading : .center)
        }
        .frame(maxWidth: .infinity, alignment: isWide ? .leading : .center)
        .padding(.top, 12)
    }

    private func summary(_ tracks: [Track]) -> String {
        let seconds = tracks.reduce(0) { $0 + ($1.duration ?? 0) }
        guard seconds >= 60 else { return songCount(tracks.count) }
        let length = Duration.seconds(seconds).formatted(.units(allowed: [.hours, .minutes], width: .wide))
        return "\(songCount(tracks.count)) · \(length)"
    }
}
