import SwiftUI
import MapKit

/// 收藏夹界面
struct FavoritesScreen: View {
    @StateObject private var simulator = LocationSimulator.shared
    @State private var favorites: [FavoriteLocation] = []
    @State private var editMode = false
    @State private var showAddSheet = false

    var body: some View {
        NavigationStack {
            Group {
                if favorites.isEmpty {
                    emptyState
                } else {
                    favoritesList
                }
            }
            .navigationTitle("⭐ 收藏夹")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 4) {
                        Button {
                            editMode.toggle()
                        } label: {
                            Text(editMode ? "完成" : "编辑")
                                .font(.subheadline)
                        }

                        Button {
                            showAddSheet = true
                        } label: {
                            Image(systemName: "plus")
                        }
                    }
                }
            }
            .onAppear { loadFavorites() }
            .sheet(isPresented: $showAddSheet) {
                AddFavoriteSheet(onAdd: { fav in
                    _ = StorageManager.shared.addFavorite(fav)
                    loadFavorites()
                })
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "star.slash")
                .font(.system(size: 48))
                .foregroundColor(.secondary)
            Text("还没有收藏地点")
                .font(.headline)
            Text("在地图上长按选择位置\n或点击右上角 + 号添加")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    private var favoritesList: some View {
        List {
            ForEach(favorites) { fav in
                FavoriteRow(fav: fav)
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) {
                            favorites = StorageManager.shared.removeFavorite(id: fav.id)
                        } label: {
                            Label("删除", systemImage: "trash")
                        }
                    }
                    .onTapGesture {
                        simulator.teleport(to: fav.coordinate)
                    }
            }
            .onDelete { indexSet in
                for i in indexSet {
                    favorites = StorageManager.shared.removeFavorite(id: favorites[i].id)
                }
            }
        }
        .listStyle(.insetGrouped)
    }

    private func loadFavorites() {
        favorites = StorageManager.shared.loadFavorites()
    }
}

// MARK: - 收藏行
struct FavoriteRow: View {
    let fav: FavoriteLocation

    var body: some View {
        HStack(spacing: 12) {
            Text(fav.icon)
                .font(.title2)

            VStack(alignment: .leading, spacing: 2) {
                Text(fav.name)
                    .font(.subheadline)
                    .fontWeight(.medium)

                Text(String(format: "%.4f, %.4f", fav.latitude, fav.longitude))
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .monospacedDigit()
            }

            Spacer()

            Image(systemName: "location.fill")
                .font(.caption)
                .foregroundColor(.blue)
                .padding(8)
                .background(.blue.opacity(0.1))
                .clipShape(Circle())
        }
        .padding(.vertical, 4)
    }
}

// MARK: - 添加收藏 Sheet
struct AddFavoriteSheet: View {
    let onAdd: (FavoriteLocation) -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var latText = ""
    @State private var lonText = ""
    @State private var selectedIcon = "📍"
    @State private var searchResults: [SearchResultItem] = []
    @State private var searchQuery = ""

    private let icons = ["📍", "🏠", "🏢", "🏛", "🏝", "⛰", "🏕", "🎯", "⭐", "❤️", "🏪", "🏫"]

    var body: some View {
        NavigationStack {
            Form {
                Section("名称 & 图标") {
                    TextField("地点名称", text: $name)

                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6)) {
                        ForEach(icons, id: \.self) { icon in
                            Button {
                                selectedIcon = icon
                            } label: {
                                Text(icon)
                                    .font(.title2)
                                    .padding(6)
                                    .background(selectedIcon == icon ? Color.blue.opacity(0.3) : Color.clear)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                        }
                    }
                }

                Section("坐标") {
                    TextField("纬度 (-90 ~ 90)", text: $latText)
                        .keyboardType(.decimalPad)
                    TextField("经度 (-180 ~ 180)", text: $lonText)
                        .keyboardType(.decimalPad)
                }

                Section("或搜索地址") {
                    TextField("搜索地址...", text: $searchQuery)
                        .onSubmit { search() }

                    ForEach(searchResults) { item in
                        Button {
                            name = item.name
                            latText = String(format: "%.6f", item.latitude)
                            lonText = String(format: "%.6f", item.longitude)
                            searchResults = []
                        } label: {
                            VStack(alignment: .leading) {
                                Text(item.name).font(.subheadline)
                                if let subtitle = item.subtitle {
                                    Text(subtitle)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("添加收藏")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        guard !name.isEmpty,
                              let lat = Double(latText), let lon = Double(lonText),
                              (-90...90).contains(lat), (-180...180).contains(lon) else {
                            return
                        }
                        onAdd(FavoriteLocation(name: name, latitude: lat, longitude: lon, icon: selectedIcon))
                        dismiss()
                    }
                    .disabled(name.isEmpty)
                }
            }
        }
    }

    private func search() {
        guard !searchQuery.isEmpty else { return }
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = searchQuery
        MKLocalSearch(request: request).start { response, _ in
            searchResults = response?.mapItems.map {
                SearchResultItem(
                    name: $0.name ?? "",
                    subtitle: $0.placemark.title,
                    latitude: $0.placemark.coordinate.latitude,
                    longitude: $0.placemark.coordinate.longitude,
                    placemark: $0.placemark
                )
            } ?? []
        }
    }
}
