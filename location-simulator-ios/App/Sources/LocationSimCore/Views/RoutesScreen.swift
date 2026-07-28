import SwiftUI
import MapKit
import UniformTypeIdentifiers

/// 路线管理界面
struct RoutesScreen: View {
    @StateObject private var simulator = LocationSimulator.shared
    @State private var routes: [SimulatedRoute] = []
    @State private var showCreateRoute = false
    @State private var showGPXImporter = false
    @State private var gpxError: String?

    var body: some View {
        NavigationStack {
            Group {
                if routes.isEmpty {
                    emptyState
                } else {
                    routesList
                }
            }
            .navigationTitle("🗺️ 路线")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 4) {
                        Button {
                            showGPXImporter = true
                        } label: {
                            Image(systemName: "doc.badge.plus")
                        }

                        Button {
                            showCreateRoute = true
                        } label: {
                            Image(systemName: "plus")
                        }
                    }
                }
            }
            .onAppear { loadRoutes() }
            .sheet(isPresented: $showCreateRoute) {
                CreateRouteSheet(onSave: { route in
                    var saved = StorageManager.shared.loadRoutes()
                    saved.append(route)
                    StorageManager.shared.saveRoutes(saved)
                    loadRoutes()
                })
            }
            .fileImporter(isPresented: $showGPXImporter, allowedContentTypes: [.xml, UTType(filenameExtension: "gpx") ?? .xml]) { result in
                handleGPXImport(result)
            }
            .alert("导入错误", isPresented: .constant(gpxError != nil)) {
                Button("确定") { gpxError = nil }
            } message: {
                Text(gpxError ?? "")
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "point.topleft.down.to.point.bottomright.curvepath")
                .font(.system(size: 48))
                .foregroundColor(.secondary)
            Text("还没有路线")
                .font(.headline)
            Text("创建自定义路线或导入 GPX 文件")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)

            HStack(spacing: 16) {
                Button {
                    showCreateRoute = true
                } label: {
                    Label("创建路线", systemImage: "plus")
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                        .background(.blue)
                        .foregroundColor(.white)
                        .clipShape(Capsule())
                }

                Button {
                    showGPXImporter = true
                } label: {
                    Label("导入 GPX", systemImage: "doc")
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                        .background(.secondary.opacity(0.2))
                        .foregroundColor(.primary)
                        .clipShape(Capsule())
                }
            }
        }
    }

    private var routesList: some View {
        List {
            ForEach(routes) { route in
                RouteRow(route: route)
                    .onTapGesture {
                        simulator.startRoute(route)
                    }
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) {
                            var saved = StorageManager.shared.loadRoutes()
                            saved.removeAll { $0.id == route.id }
                            StorageManager.shared.saveRoutes(saved)
                            loadRoutes()
                        } label: {
                            Label("删除", systemImage: "trash")
                        }
                    }
            }
        }
        .listStyle(.insetGrouped)
    }

    private func loadRoutes() {
        routes = StorageManager.shared.loadRoutes()
    }

    private func handleGPXImport(_ result: Result<URL, Error>) {
        switch result {
        case .success(let url):
            do {
                let data = try Data(contentsOf: url)
                let parsed = try GPXParser.parse(data)

                let waypoints = parsed.waypoints.map {
                    SimulatedRoute.RouteWaypoint(latitude: $0.0, longitude: $0.1)
                }
                let route = SimulatedRoute(name: parsed.name, waypoints: waypoints)

                var saved = StorageManager.shared.loadRoutes()
                saved.append(route)
                StorageManager.shared.saveRoutes(saved)
                loadRoutes()
            } catch {
                gpxError = error.localizedDescription
            }
        case .failure(let error):
            gpxError = error.localizedDescription
        }
    }
}

// MARK: - 路线行
struct RouteRow: View {
    let route: SimulatedRoute

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(route.name)
                        .font(.subheadline)
                        .fontWeight(.semibold)
                    Text("\(route.waypoints.count) 个航点")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Spacer()

                Image(systemName: "play.circle")
                    .font(.title2)
                    .foregroundColor(.blue)
            }

            // 路线预览
            RoutePreviewMap(coordinates: route.coordinates)
                .frame(height: 100)
                .clipShape(RoundedRectangle(cornerRadius: 8))

            HStack {
                Label(String(format: "%.1f km", route.totalDistance / 1000), systemImage: "ruler")
                    .font(.caption)
                    .foregroundColor(.secondary)

                Spacer()

                let estTime = route.totalDistance / 5.0 // 5m/s driving
                Label(String(format: "~%.0f min", estTime / 60), systemImage: "clock")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 8)
    }
}

// MARK: - 路线预览地图
struct RoutePreviewMap: View {
    let coordinates: [CLLocationCoordinate2D]

    var body: some View {
        Map {
            if let first = coordinates.first {
                Marker("S", coordinate: first)
                    .tint(.green)
            }
            if let last = coordinates.last, coordinates.count > 1 {
                Marker("E", coordinate: last)
                    .tint(.red)
            }
            if coordinates.count >= 2 {
                MapPolyline(coordinates: coordinates)
                    .stroke(.blue, lineWidth: 2)
            }
        }
        .mapStyle(.standard(elevation: .flat))
        .allowsHitTesting(false)
    }
}

// MARK: - 创建路线 Sheet
struct CreateRouteSheet: View {
    let onSave: (SimulatedRoute) -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var routeName = ""
    @State private var waypoints: [SimulatedRoute.RouteWaypoint] = []
    @State private var latText = ""
    @State private var lonText = ""
    @State private var wpName = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("路线名称") {
                    TextField("路线名称", text: $routeName)
                }

                Section("添加航点") {
                    HStack {
                        TextField("纬度", text: $latText)
                            .keyboardType(.decimalPad)
                        TextField("经度", text: $lonText)
                            .keyboardType(.decimalPad)
                    }
                    TextField("备注 (可选)", text: $wpName)

                    Button {
                        guard let lat = Double(latText), let lon = Double(lonText) else { return }
                        waypoints.append(SimulatedRoute.RouteWaypoint(
                            latitude: lat, longitude: lon,
                            name: wpName.isEmpty ? nil : wpName
                        ))
                        latText = ""
                        lonText = ""
                        wpName = ""
                    } label: {
                        Label("添加航点", systemImage: "plus")
                    }
                    .disabled(latText.isEmpty || lonText.isEmpty)
                }

                if !waypoints.isEmpty {
                    Section("已添加 (\(waypoints.count) 个)") {
                        ForEach(Array(waypoints.enumerated()), id: \.offset) { i, wp in
                            HStack {
                                Text("\(i+1)")
                                    .font(.caption)
                                    .fontWeight(.bold)
                                    .frame(width: 24, height: 24)
                                    .background(i == 0 ? Color.green : i == waypoints.count - 1 ? Color.red : Color.blue)
                                    .foregroundColor(.white)
                                    .clipShape(Circle())

                                VStack(alignment: .leading) {
                                    Text(wp.name ?? "航点 \(i+1)")
                                        .font(.subheadline)
                                    Text(String(format: "%.4f, %.4f", wp.latitude, wp.longitude))
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                        .monospacedDigit()
                                }
                            }
                        }
                        .onDelete { indexSet in
                            waypoints.remove(atOffsets: indexSet)
                        }
                    }
                }
            }
            .navigationTitle("创建路线")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        let name = routeName.isEmpty ? "路线 \(Date().formatted(date: .omitted, time: .shortened))" : routeName
                        onSave(SimulatedRoute(name: name, waypoints: waypoints))
                        dismiss()
                    }
                    .disabled(waypoints.count < 2)
                }
            }
        }
    }
}
