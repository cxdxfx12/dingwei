import React, { useRef, useState } from 'react'
import { importGPX } from '../utils/api'

export default function GPXUploader({ onRouteLoaded, waypoints }) {
  const fileInputRef = useRef(null)
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState(null)

  async function handleFileChange(e) {
    const file = e.target.files?.[0]
    if (!file) return

    // 验证文件类型
    if (!file.name.toLowerCase().endsWith('.gpx')) {
      setError('仅支持 .gpx 格式文件')
      return
    }

    setLoading(true)
    setError(null)

    try {
      const result = await importGPX(file)
      if (result.success && result.route) {
        onRouteLoaded?.(result.route)
        setError(null)
      } else {
        setError('无法解析 GPX 文件')
      }
    } catch (err) {
      setError(err.response?.data?.detail || '文件导入失败')
    } finally {
      setLoading(false)
      // 重置 input 以允许重复导入同一文件
      if (fileInputRef.current) {
        fileInputRef.current.value = ''
      }
    }
  }

  function handleExport() {
    if (!waypoints || waypoints.length === 0) return

    // 构建 GPX 内容
    const wptXml = waypoints
      .map(
        (wp, i) =>
          `      <trkpt lat="${wp.latitude.toFixed(8)}" lon="${wp.longitude.toFixed(8)}">\n        <name>WP${i + 1}</name>\n      </trkpt>`
      )
      .join('\n')

    const gpxContent = [
      '<?xml version="1.0" encoding="UTF-8"?>',
      '<gpx version="1.1" creator="LocationSim" xmlns="http://www.topografix.com/GPX/1/1">',
      '  <trk>',
      '    <name>LocationSim Route</name>',
      '    <trkseg>',
      wptXml,
      '    </trkseg>',
      '  </trk>',
      '</gpx>',
    ].join('\n')

    // 触发下载
    const blob = new Blob([gpxContent], { type: 'application/gpx+xml' })
    const url = URL.createObjectURL(blob)
    const a = document.createElement('a')
    a.href = url
    a.download = `route_${Date.now()}.gpx`
    a.click()
    URL.revokeObjectURL(url)
  }

  return (
    <div className="panel">
      <div className="panel-title">📂 GPX 路线文件</div>

      <div className="btn-group">
        <button
          className="btn btn-ghost btn-sm"
          onClick={() => fileInputRef.current?.click()}
          disabled={loading}
          style={{ flex: 1 }}
        >
          {loading ? '⏳ 导入中...' : '📥 导入 GPX'}
        </button>
        <button
          className="btn btn-ghost btn-sm"
          onClick={handleExport}
          disabled={!waypoints || waypoints.length === 0}
          style={{ flex: 1 }}
        >
          📤 导出 GPX
        </button>
      </div>

      <input
        ref={fileInputRef}
        type="file"
        accept=".gpx"
        onChange={handleFileChange}
        style={{ display: 'none' }}
      />

      {error && (
        <div style={{ marginTop: 8, fontSize: 12, color: 'var(--danger)', textAlign: 'center' }}>
          {error}
        </div>
      )}

      <div style={{ marginTop: 8, fontSize: 11, color: 'var(--text-tertiary)', textAlign: 'center' }}>
        支持标准 GPX 1.1 格式的航点和路线
      </div>
    </div>
  )
}
