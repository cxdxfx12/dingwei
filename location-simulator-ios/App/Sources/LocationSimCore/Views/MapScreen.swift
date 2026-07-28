import SwiftUI
import MapKit

/// 地图主界面
struct MapScreen: View {
    @StateObject private var simulator = LocationSimulator.shared
    @State private var camera: MapCameraPosition = .region(MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 31.2304, longitude: 121.4737),
        span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
    ))
    @State private var selectedCoordinate: CLLocationCoordinate2D?
    @State private var routePoints: [CLLocationCoordinate2D] = []
    @State private var searchQuery = ""
    @State private var searchResults: [SearchResultItem] = []
    @State private var showSearchResults = false
    @State private var showTeleportConfirm = false
    @State private var showAddToFavorites = false
    @State private var favoriteName = ""

    // 自定义标记
    @State private var markers: [MapMarker] = []

    var body: some View {
        ZStack {
            // ---- 地图 ----
            MapReader { proxy in
                Map(position: $camera) {
                    // 当前模拟位置
                    if let coord = simulator.currentCoordinate {
                        Annotation("📍 当前位置", coordinate: coord) {
                            CurrentLocationPin()
                        }
                    }

                    // 选中位置
                    if let coord = selectedCoordinate {
                        Annotation("", coordinate: coord) {
                            Image(systemName: "mappin.circle.fill")
                                .font(.title)
                                .foregroundColor(.red)
                                .background(Circle().fill(.white))
                        }
                    }

                    // 路线点
                    ForEach(Array(routePoints.enumerated()), id: \.offset) { i, point in
                        Annotation("", coordinate: point) {
                            Text("\(i+1)")
                                .font(.caption2)
                                .fontWeight(.bold)
                                .padding(4)
                                .background(i == 0 ? Color.green : i == routePoints.count - 1 ? Color.red : Color.blue)
                                .foregroundColor(.white)
                                .clipShape(Circle())
                        }
                    }

                    // 路线连线
                    if routePoints.count >= 2 {
                        MapPolyline(coordinates: routePoints)
                            .stroke(.blue, lineWidth: 3)
                    }
                }
                .mapStyle(.standard(elevation: .realistic))
                .mapControls {
                    MapCompass()
                    MapScaleView()
                    MapUserLocationButton()
                }
                .onTapGesture { position in
                    if let coord = proxy.convert(position, from: .local) {
                        selectedCoordinate = coord
                        showTeleportConfirm = true
                    }
                }
            }

            // ---- 搜索栏 ----
            VStack {
                HStack {
                    HStack {
                        Image(systemName: "magnifyingglass")
                            .foregroundColor(.secondary)
                        TextField("搜索地点...", text: $searchQuery)
                            .textFieldStyle(.plain)
                            .onSubmit { performSearch() }

                        if !searchQuery.isEmpty {
                            Button { clearSearch() } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                    .padding(10)
                    .background(.regularMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 12))

                    // 路线按钮
                    Button {
                        if let coord = selectedCoordinate {
                            routePoints.append(coord)
                        }
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title2)
                            .foregroundColor(.blue)
                    }
                    .disabled(selectedCoordinate == nil)
                }
                .padding(.horizontal)
                .padding(.top, 8)

                // 搜索结果
                if showSearchResults {
                    ScrollView {
                        VStack(spacing: 0) {
                            ForEach(searchResults) { item in
                                SearchResultRow(item: item)
                                    .onTapGesture { selectSearchResult(item) }
                            }
                        }
                        .background(.regularMaterial)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .frame(maxHeight: 300)
                    .padding(.horizontal)
                }

                Spacer()
            }
        }
        // ---- 确认对话框 ----
        .confirmationDialog("操作", isPresented: $showTeleportConfirm) {
            if let coord = selectedCoordinate {
                Button("📍 传送定位到此") {
                    simulator.teleport(to: coord)
                }
                Button("📍 添加到路线") {
                    routePoints.append(coord)
                }
                Button("⭐ 添加到收藏") {
                    favoriteName = ""
                    showAddToFavorites = true
                }
                Button("取消", role: .cancel) {}
            }
        }
        // ---- 收藏名称输入 ----
        .alert("添加收藏", isPresented: $showAddToFavorites) {
            TextField("地点名称", text: $favoriteName)
            Button("保存") {
                if let coord = selectedCoordinate, !favoriteName.isEmpty {
                    let fav = FavoriteLocation(name: favoriteName, latitude: coord.latitude, longitude: coord.longitude)
                    _ = StorageManager.shared.addFavorite(fav)
                }
            }
            Button("取消", role: .cancel) {}
        }
    }

    // MARK: - 搜索
    private func performSearch() {
        guard !searchQuery.isEmpty else { return }

        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = searchQuery
        request.resultTypes = .address

        MKLocalSearch(request: request).start { response, _ in
            guard let items = response?.mapItems else { return }
            searchResults = items.map {
                SearchResultItem(
                    name: $0.name ?? "未知",
                    subtitle: $0.placemark.title,
                    latitude: $0.placemark.coordinate.latitude,
                    longitude: $0.placemark.coordinate.longitude,
                    placemark: $0.placemark
                )
            }
            showSearchResults = !searchResults.isEmpty
        }
    }

    private func selectSearchResult(_ item: SearchResultItem) {
        selectedCoordinate = item.coordinate
        camera = .region(MKCoordinateRegion(center: item.coordinate, span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)))
        showSearchResults = false
        searchQuery = item.name
        showTeleportConfirm = true
    }

    private func clearSearch() {
        searchQuery = ""
        searchResults = []
        showSearchResults = false
    }
}

// MARK: - 当前位置图钉
struct CurrentLocationPin: View {
    @State private var animate = false

    var body: some View {
        ZStack {
            Circle()
                .fill(.blue.opacity(0.3))
                .frame(width: animate ? 60 : 40, height: animate ? 60 : 40)
            Circle()
                .fill(.white)
                .frame(width: 16, height: 16)
            Circle()
                .fill(.blue)
                .frame(width: 8, height: 8)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
                animate = true
            }
        }
    }
}

// MARK: - 搜索结果行
struct SearchResultRow: View {
    let item: SearchResultItem

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "mappin.and.ellipse")
                .font(.title3)
                .foregroundColor(.blue)
                .frame(width: 32)

            VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .lineLimit(1)
                if let subtitle = item.subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer()

            Text(String(format: "%.4f, %.4f", item.latitude, item.longitude))
                .font(.caption2)
                .foregroundColor(.secondary)
                .monospacedDigit()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}
