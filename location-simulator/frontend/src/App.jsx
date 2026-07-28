import React, { useState, useEffect, useCallback } from 'react'
import MapView from './components/MapView'
import SearchBar from './components/SearchBar'
import DevicePanel from './components/DevicePanel'
import RouteSimulator from './components/RouteSimulator'
import Favorites from './components/Favorites'
import GPXUploader from './components/GPXUploader'
import StatusBar from './components/StatusBar'
import { useWebSocket } from './hooks/useWebSocket'
import {
  fetchDevices,
  selectDevice,
  teleport,
  startRoute,
  stopSimulation,
  pauseSimulation,
  resumeSimulation,
  getSimulationState,
  fetchFavorites,
  addFavorite,
  deleteFavorite,
  healthCheck,
  reverseGeocode,
} from './utils/api'

const SPEED_PRESETS = [
  { label: '🚶 步行', value: 1.4, color: 'var(--success)' },
  { label: '🏃 跑步', value: 4.0, color: 'var(--warning)' },
  { label: '🚗 开车', value: 12.0, color: 'var(--accent)' },
  { label: '🚄 高铁', value: 80.0, color: 'var(--danger)' },
]

export default function App() {
  // ---- 状态管理 ----
  const [devices, setDevices] = useState([])
  const [activeDevice, setActiveDevice] = useState(null)
  const [simState, setSimState] = useState({ state: 'idle', mode: 'teleport' })
  const [favorites, setFavorites] = useState([])
  const [toast, setToast] = useState(null)
  const [routeWaypoints, setRouteWaypoints] = useState([])
  const [selectedPosition, setSelectedPosition] = useState(null)
  const [currentSpeed, setCurrentSpeed] = useState(5.0)
  const [serverStatus, setServerStatus] = useState('checking')

  const { connected: wsConnected, subscribe } = useWebSocket()

  // ---- Toast 通知 ----
  const showToast = useCallback((message, type = 'info') => {
    setToast({ message, type })
    setTimeout(() => setToast(null), 3000)
  }, [])

  // ---- WebSocket 订阅 ----
  useEffect(() => {
    const unsub1 = subscribe('simulation_state', (data) => {
      setSimState(data)
    })
    const unsub2 = subscribe('location_changed', (data) => {
      if (data.success) {
        showToast(`定位已更新: ${data.location?.latitude?.toFixed(6)}, ${data.location?.longitude?.toFixed(6)}`, 'success')
      }
    })
    const unsub3 = subscribe('device_selected', (data) => {
      setActiveDevice(data)
    })
    const unsub4 = subscribe('favorites_updated', (data) => {
      setFavorites(data)
    })
    return () => { unsub1(); unsub2(); unsub3(); unsub4() }
  }, [subscribe, showToast])

  // ---- 初始化数据 ----
  useEffect(() => {
    loadDevices()
    loadFavorites()
    checkServer()
    const interval = setInterval(checkServer, 30000)
    return () => clearInterval(interval)
  }, [])

  async function checkServer() {
    try {
      await healthCheck()
      setServerStatus('ok')
    } catch {
      setServerStatus('error')
    }
  }

  async function loadDevices() {
    try {
      const result = await fetchDevices()
      if (result.success) {
        setDevices(result.devices || [])
        if (result.active_udid) {
          const active = result.devices.find((d) => d.udid === result.active_udid)
          if (active) setActiveDevice(active)
        }
      }
    } catch (e) {
      console.error('Failed to load devices:', e)
    }
  }

  async function loadFavorites() {
    try {
      const result = await fetchFavorites()
      if (result.success) setFavorites(result.favorites || [])
    } catch (e) {
      console.error('Failed to load favorites:', e)
    }
  }

  // ---- 设备选择 ----
  async function handleSelectDevice(udid) {
    try {
      const result = await selectDevice(udid)
      if (result.success) {
        setActiveDevice(result.device)
        showToast(`已连接: ${result.device.name}`, 'success')
      } else {
        showToast(result.message || '设备连接失败', 'error')
      }
    } catch (e) {
      showToast('设备连接失败', 'error')
    }
  }

  // ---- 定位操作 ----
  async function handleTeleport(lat, lon) {
    if (!activeDevice) {
      showToast('请先选择目标设备', 'error')
      return
    }
    try {
      const result = await teleport(lat, lon)
      if (result.success) {
        setSelectedPosition({ lat, lon })
        showToast(result.message, 'success')
      } else {
        showToast(result.message, 'error')
      }
    } catch (e) {
      showToast('定位传送失败', 'error')
    }
  }

  async function handleStartRoute(waypoints) {
    if (!activeDevice) {
      showToast('请先选择目标设备', 'error')
      return
    }
    if (waypoints.length < 2) {
      showToast('路线至少需要2个点', 'error')
      return
    }
    try {
      const result = await startRoute(waypoints, '自定义路线', {
        speed: currentSpeed,
        loop: false,
        reverseOnComplete: false,
      })
      if (result.success) {
        showToast(result.message, 'success')
      } else {
        showToast(result.message, 'error')
      }
    } catch (e) {
      showToast('路线模拟启动失败', 'error')
    }
  }

  async function handleStop() {
    try {
      const result = await stopSimulation()
      if (result.success) showToast('模拟已停止', 'info')
    } catch (e) {
      showToast('停止失败', 'error')
    }
  }

  async function handlePause() {
    try {
      await pauseSimulation()
      showToast('已暂停', 'info')
    } catch (e) {
      showToast('暂停失败', 'error')
    }
  }

  async function handleResume() {
    try {
      await resumeSimulation()
      showToast('已恢复', 'info')
    } catch (e) {
      showToast('恢复失败', 'error')
    }
  }

  // ---- 收藏操作 ----
  async function handleAddFavorite(name, lat, lon) {
    try {
      const result = await addFavorite(name, lat, lon)
      if (result.success) {
        showToast('已添加到收藏', 'success')
        loadFavorites()
      }
    } catch (e) {
      showToast('收藏失败', 'error')
    }
  }

  async function handleDeleteFavorite(id) {
    try {
      await deleteFavorite(id)
      showToast('已删除', 'info')
      loadFavorites()
    } catch (e) {
      showToast('删除失败', 'error')
    }
  }

  // ---- 地图点击 ----
  async function handleMapClick(lat, lon) {
    setSelectedPosition({ lat, lon })
    // 添加到路线
    setRouteWaypoints((prev) => [...prev, { latitude: lat, longitude: lon }])
    // 反向地理编码
    try {
      const result = await reverseGeocode(lat, lon)
      console.log('Clicked location:', result.name)
    } catch {}
  }

  function handleClearRoute() {
    setRouteWaypoints([])
  }

  // ---- 渲染 ----
  const isSimRunning = simState.state === 'running'
  const isSimPaused = simState.state === 'paused'

  return (
    <div className="app-container">
      {/* ---- Toast ---- */}
      {toast && (
        <div className={`toast ${toast.type}`}>
          {toast.message}
        </div>
      )}

      {/* ---- 侧边栏 ---- */}
      <aside className="sidebar">
        <div className="sidebar-header">
          <div className="sidebar-logo">📍</div>
          <div>
            <div className="sidebar-title">LocationSim</div>
            <div className="sidebar-subtitle">iOS 定位模拟器</div>
          </div>
        </div>

        <div className="sidebar-content">
          {/* 搜索 */}
          <div className="panel">
            <div className="panel-title">🔍 搜索地点</div>
            <SearchBar onSelect={(loc) => {
              handleTeleport(loc.latitude, loc.longitude)
            }} />
          </div>

          {/* 设备管理 */}
          <DevicePanel
            devices={devices}
            activeDevice={activeDevice}
            onSelect={handleSelectDevice}
            onRefresh={loadDevices}
          />

          {/* 路线模拟控制 */}
          <RouteSimulator
            simState={simState}
            waypoints={routeWaypoints}
            speedPresets={SPEED_PRESETS}
            currentSpeed={currentSpeed}
            onSpeedChange={setCurrentSpeed}
            onTeleport={handleTeleport}
            onStartRoute={handleStartRoute}
            onStop={handleStop}
            onPause={handlePause}
            onResume={handleResume}
            onClearRoute={handleClearRoute}
          />

          {/* GPX 导入导出 */}
          <GPXUploader
            onRouteLoaded={(route) => {
              setRouteWaypoints(route.waypoints)
              if (route.waypoints.length >= 2) {
                handleStartRoute(route.waypoints)
              }
            }}
            waypoints={routeWaypoints}
          />

          {/* 收藏夹 */}
          <Favorites
            favorites={favorites}
            onSelect={(fav) => handleTeleport(fav.latitude, fav.longitude)}
            onAdd={handleAddFavorite}
            onDelete={handleDeleteFavorite}
            currentPosition={selectedPosition}
          />
        </div>
      </aside>

      {/* ---- 地图区域 ---- */}
      <main className="map-area">
        <MapView
          selectedPosition={selectedPosition}
          waypoints={routeWaypoints}
          simState={simState}
          onMapClick={handleMapClick}
        />

        {/* 坐标显示 */}
        {selectedPosition && (
          <div className="coord-display">
            <span className="coord-label">📍</span>
            {selectedPosition.lat.toFixed(6)}, {selectedPosition.lon.toFixed(6)}
          </div>
        )}

        {/* 底栏状态 */}
        <StatusBar
          wsConnected={wsConnected}
          serverStatus={serverStatus}
          deviceCount={devices.length}
          activeDevice={activeDevice}
          simState={simState}
        />
      </main>
    </div>
  )
}
