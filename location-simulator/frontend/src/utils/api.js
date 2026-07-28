/**
 * LocationSim API 客户端
 * 封装所有后端 REST API 调用
 */
import axios from 'axios'

const API_BASE = '/api'

const api = axios.create({
  baseURL: API_BASE,
  timeout: 15000,
  headers: { 'Content-Type': 'application/json' },
})

// ==================== 设备管理 ====================

export async function fetchDevices() {
  const { data } = await api.get('/devices')
  return data
}

export async function selectDevice(udid) {
  const { data } = await api.post('/devices/select', { udid })
  return data
}

export async function getDeviceInfo(udid) {
  const { data } = await api.get(`/devices/${udid}`)
  return data
}

// ==================== 定位模拟 ====================

export async function teleport(latitude, longitude) {
  const { data } = await api.post('/location/teleport', { latitude, longitude })
  return data
}

export async function startRoute(waypoints, name = '自定义路线', config = {}) {
  const { data } = await api.post('/location/route', {
    waypoints,
    name,
    config: {
      speed: config.speed ?? 5.0,
      loop: config.loop ?? false,
      reverse_on_complete: config.reverseOnComplete ?? false,
      update_interval: config.updateInterval ?? 1.0,
      jitter: config.jitter ?? 0.0,
    },
  })
  return data
}

export async function pauseSimulation() {
  const { data } = await api.post('/location/pause')
  return data
}

export async function resumeSimulation() {
  const { data } = await api.post('/location/resume')
  return data
}

export async function stopSimulation() {
  const { data } = await api.post('/location/stop')
  return data
}

export async function setSpeed(speed) {
  const { data } = await api.put(`/location/speed?speed=${speed}`)
  return data
}

export async function getSimulationState() {
  const { data } = await api.get('/location/state')
  return data
}

// ==================== 收藏夹 ====================

export async function fetchFavorites() {
  const { data } = await api.get('/favorites')
  return data
}

export async function addFavorite(name, latitude, longitude, icon = '📍') {
  const { data } = await api.post('/favorites', { name, latitude, longitude, icon })
  return data
}

export async function deleteFavorite(id) {
  const { data } = await api.delete(`/favorites/${id}`)
  return data
}

// ==================== GPX ====================

export async function importGPX(file) {
  const formData = new FormData()
  formData.append('file', file)
  const { data } = await axios.post(`${API_BASE}/gpx/import`, formData, {
    headers: { 'Content-Type': 'multipart/form-data' },
    timeout: 30000,
  })
  return data
}

// ==================== 健康检查 ====================

export async function healthCheck() {
  const { data } = await api.get('/health')
  return data
}

// ==================== 地理编码 (Nominatim) ====================

export async function searchLocation(query) {
  const { data } = await axios.get(
    `https://nominatim.openstreetmap.org/search`,
    {
      params: {
        q: query,
        format: 'json',
        limit: 5,
        addressdetails: 1,
        'accept-language': 'zh',
      },
      timeout: 10000,
      headers: {
        'User-Agent': 'LocationSim/1.0',
      },
    }
  )
  return data.map((item) => ({
    name: item.display_name,
    latitude: parseFloat(item.lat),
    longitude: parseFloat(item.lon),
    type: item.type,
    category: item.category,
  }))
}

export async function reverseGeocode(lat, lon) {
  const { data } = await axios.get(
    `https://nominatim.openstreetmap.org/reverse`,
    {
      params: {
        lat,
        lon,
        format: 'json',
        zoom: 18,
        'accept-language': 'zh',
      },
      timeout: 10000,
      headers: {
        'User-Agent': 'LocationSim/1.0',
      },
    }
  )
  return {
    name: data.display_name || '未知位置',
    latitude: lat,
    longitude: lon,
  }
}
