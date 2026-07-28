import React, { useRef, useEffect, useMemo, useState } from 'react'
import {
  MapContainer,
  TileLayer,
  Marker,
  Polyline,
  Popup,
  useMapEvents,
  useMap,
} from 'react-leaflet'
import L from 'leaflet'

// 修复 Leaflet 默认图标问题
delete L.Icon.Default.prototype._getIconUrl
L.Icon.Default.mergeOptions({
  iconRetinaUrl: 'https://unpkg.com/leaflet@1.9.4/dist/images/marker-icon-2x.png',
  iconUrl: 'https://unpkg.com/leaflet@1.9.4/dist/images/marker-icon.png',
  shadowUrl: 'https://unpkg.com/leaflet@1.9.4/dist/images/marker-shadow.png',
})

// ---- 自定义图标 ----
const LOCATION_ICON = new L.Icon({
  iconUrl: 'data:image/svg+xml;base64,' + btoa(`
    <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 32 32" width="32" height="32">
      <circle cx="16" cy="16" r="14" fill="#007aff" opacity="0.3"/>
      <circle cx="16" cy="16" r="8" fill="#007aff" stroke="white" stroke-width="2"/>
      <circle cx="16" cy="16" r="3" fill="white"/>
    </svg>
  `),
  iconSize: [32, 32],
  iconAnchor: [16, 16],
})

const WAYPOINT_ICON = new L.Icon({
  iconUrl: 'data:image/svg+xml;base64,' + btoa(`
    <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" width="24" height="24">
      <circle cx="12" cy="12" r="10" fill="#34c759" stroke="white" stroke-width="2"/>
      <text x="12" y="16" text-anchor="middle" fill="white" font-size="12" font-weight="bold"></text>
    </svg>
  `),
  iconSize: [24, 24],
  iconAnchor: [12, 12],
})

const SIM_CURRENT_ICON = new L.Icon({
  iconUrl: 'data:image/svg+xml;base64,' + btoa(`
    <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 36 36" width="36" height="36">
      <circle cx="18" cy="18" r="16" fill="#ff9f0a" opacity="0.4"/>
      <circle cx="18" cy="18" r="6" fill="#ff9f0a" stroke="white" stroke-width="2"/>
      <circle cx="18" cy="18" r="2" fill="white"/>
      <animate attributeName="opacity" values="0.4;1;0.4" dur="1.5s" repeatCount="indefinite"/>
    </svg>
  `),
  iconSize: [36, 36],
  iconAnchor: [18, 18],
})

// ---- 内部组件：处理地图点击 ----
function MapClickHandler({ onMapClick }) {
  useMapEvents({
    click(e) {
      const { lat, lng } = e.latlng
      onMapClick(lat, lng)
    },
  })
  return null
}

// ---- 内部组件：自动居中 ----
function MapCenterUpdater({ center }) {
  const map = useMap()
  useEffect(() => {
    if (center) {
      map.setView([center.lat, center.lon], map.getZoom(), {
        animate: true,
        duration: 0.5,
      })
    }
  }, [center, map])
  return null
}

// ---- 内部组件：自动缩放以适应路线 ----
function FitBounds({ waypoints }) {
  const map = useMap()
  useEffect(() => {
    if (waypoints && waypoints.length > 0) {
      const bounds = waypoints.map((wp) => [wp.latitude, wp.longitude])
      map.fitBounds(bounds, { padding: [50, 50], animate: true })
    }
  }, [waypoints.length > 0 ? waypoints[0] : null])
  return null
}

// ---- 主组件 ----
export default function MapView({
  selectedPosition,
  waypoints,
  simState,
  onMapClick,
}) {
  const defaultCenter = useMemo(() => [31.2304, 121.4737], []) // 上海

  const currentCenter = useMemo(() => {
    if (simState?.current_location) {
      return {
        lat: simState.current_location.latitude,
        lon: simState.current_location.longitude,
      }
    }
    if (selectedPosition) {
      return { lat: selectedPosition.lat, lon: selectedPosition.lon }
    }
    return null
  }, [simState?.current_location, selectedPosition])

  // 路线坐标（Leaflet 格式）
  const polylinePositions = useMemo(() => {
    if (!waypoints || waypoints.length === 0) return []
    return waypoints.map((wp) => [wp.latitude, wp.longitude])
  }, [waypoints])

  return (
    <MapContainer
      center={defaultCenter}
      zoom={13}
      className="map-container"
      zoomControl={true}
      attributionControl={false}
    >
      {/* 地图瓦片（CartoDB 暗色主题） */}
      <TileLayer
        url="https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}{r}.png"
      />

      {/* 地图点击事件 */}
      <MapClickHandler onMapClick={onMapClick} />

      {/* 自动居中 */}
      <MapCenterUpdater center={currentCenter} />

      {/* 当前模拟位置标记 */}
      {simState?.current_location && simState.state === 'running' && (
        <Marker
          position={[
            simState.current_location.latitude,
            simState.current_location.longitude,
          ]}
          icon={SIM_CURRENT_ICON}
        >
          <Popup>
            <div style={{ fontSize: '12px' }}>
              <strong>📍 当前模拟位置</strong><br />
              {simState.current_location.latitude.toFixed(6)},<br />
              {simState.current_location.longitude.toFixed(6)}<br />
              进度: {simState.progress}%
            </div>
          </Popup>
        </Marker>
      )}

      {/* 选中的传送位置 */}
      {selectedPosition && !simState?.current_location && (
        <Marker
          position={[selectedPosition.lat, selectedPosition.lon]}
          icon={LOCATION_ICON}
        >
          <Popup>
            <div style={{ fontSize: '12px' }}>
              <strong>🎯 当前位置</strong><br />
              {selectedPosition.lat.toFixed(6)},<br />
              {selectedPosition.lon.toFixed(6)}
            </div>
          </Popup>
        </Marker>
      )}

      {/* 路线航点标记 */}
      {waypoints.map((wp, idx) => (
        <Marker
          key={`wp-${idx}`}
          position={[wp.latitude, wp.longitude]}
          icon={WAYPOINT_ICON}
        >
          <Popup>
            <div style={{ fontSize: '12px' }}>
              <strong>{idx === 0 ? '🟢 起点' : idx === waypoints.length - 1 ? '🔴 终点' : `航点 ${idx + 1}`}</strong><br />
              {wp.latitude.toFixed(6)},<br />
              {wp.longitude.toFixed(6)}
            </div>
          </Popup>
        </Marker>
      ))}

      {/* 路线连线 */}
      {polylinePositions.length >= 2 && (
        <Polyline
          positions={polylinePositions}
          pathOptions={{
            color: '#007aff',
            weight: 3,
            opacity: 0.7,
            dashArray: '10 5',
          }}
        />
      )}
    </MapContainer>
  )
}
