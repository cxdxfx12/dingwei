import React from 'react'

const DEVICE_ICONS = {
  'iPhone': '📱',
  'iPad': '📟',
}

function getDeviceIcon(name) {
  if (!name) return '📱'
  for (const [key, icon] of Object.entries(DEVICE_ICONS)) {
    if (name.includes(key)) return icon
  }
  return '📱'
}

function getDeviceModel(productType) {
  // 将产品类型转换为可读名称
  const models = {
    'iPhone17,1': 'iPhone 16 Pro',
    'iPhone17,2': 'iPhone 16 Pro Max',
    'iPhone17,3': 'iPhone 16',
    'iPhone17,4': 'iPhone 16 Plus',
    'iPhone16,1': 'iPhone 15 Pro',
    'iPhone16,2': 'iPhone 15 Pro Max',
    'iPhone15,4': 'iPhone 15',
    'iPhone15,5': 'iPhone 15 Plus',
    'iPhone15,2': 'iPhone 14 Pro',
    'iPhone15,3': 'iPhone 14 Pro Max',
    'iPhone14,7': 'iPhone 14',
    'iPhone14,8': 'iPhone 14 Plus',
    'iPhone14,2': 'iPhone 13 Pro',
    'iPhone14,3': 'iPhone 13 Pro Max',
    'iPhone13,2': 'iPhone 12',
    'iPhone13,3': 'iPhone 12 Pro',
  }
  return models[productType] || productType || ''
}

export default function DevicePanel({ devices, activeDevice, onSelect, onRefresh }) {
  return (
    <div className="panel">
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 12 }}>
        <div className="panel-title" style={{ marginBottom: 0 }}>📲 设备管理</div>
        <button className="btn btn-ghost btn-sm" onClick={onRefresh}>
          🔄 刷新
        </button>
      </div>

      {devices.length === 0 ? (
        <div className="empty-state">
          <div className="empty-state-icon">🔌</div>
          <div className="empty-state-text">
            未检测到 iOS 设备<br />
            请通过 USB 连接设备并开启开发者模式
          </div>
        </div>
      ) : (
        devices.map((device) => (
          <div
            key={device.udid}
            className={`device-item ${activeDevice?.udid === device.udid ? 'active' : ''}`}
            onClick={() => onSelect(device.udid)}
          >
            <div className="device-icon">{getDeviceIcon(device.name)}</div>
            <div className="device-info">
              <div className="device-name">{device.name}</div>
              <div className="device-meta">
                {getDeviceModel(device.product_type)} · iOS {device.ios_version}
                {device.connection_type === 'wifi' && ' · WiFi'}
              </div>
            </div>
            <div className={`device-status ${device.status}`} />
          </div>
        ))
      )}

      {activeDevice && (
        <div
          style={{
            marginTop: 12,
            padding: '10px 14px',
            background: 'rgba(0, 122, 255, 0.1)',
            borderRadius: 'var(--radius-sm)',
            fontSize: 12,
            color: 'var(--accent)',
            display: 'flex',
            alignItems: 'center',
            gap: 8,
          }}
        >
          ✅ 当前设备: <strong>{activeDevice.name}</strong>
        </div>
      )}
    </div>
  )
}
