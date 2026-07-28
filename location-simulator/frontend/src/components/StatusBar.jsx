import React from 'react'

export default function StatusBar({
  wsConnected,
  serverStatus,
  deviceCount,
  activeDevice,
  simState,
}) {
  const simRunning = simState?.state === 'running'
  const simPaused = simState?.state === 'paused'

  return (
    <div className="status-bar">
      {/* 服务器状态 */}
      <div className="status-item">
        <div className={`status-dot ${serverStatus === 'ok' ? 'ok' : 'error'}`} />
        <span>
          {serverStatus === 'ok' ? '服务正常' : serverStatus === 'checking' ? '检测中...' : '服务离线'}
        </span>
      </div>

      <div className="status-divider" />

      {/* WebSocket */}
      <div className="status-item">
        <div className={`status-dot ${wsConnected ? 'ok' : 'error'}`} />
        <span>{wsConnected ? '已连接' : 'WS断连'}</span>
      </div>

      <div className="status-divider" />

      {/* 设备 */}
      <div className="status-item">
        <span>📱</span>
        <span>
          {activeDevice
            ? activeDevice.name
            : deviceCount > 0
              ? `${deviceCount} 台设备`
              : '无设备'}
        </span>
      </div>

      <div className="status-divider" />

      {/* 模拟状态 */}
      <div className="status-item">
        <div
          className={`status-dot ${simRunning ? 'warn' : simPaused ? 'warn' : 'ok'}`}
          style={simRunning ? { animation: 'pulse 1.5s infinite' } : {}}
        />
        <span>
          {simRunning
            ? `模拟中 · ${simState.mode || 'route'}`
            : simPaused
              ? '已暂停'
              : '待机'}
        </span>
      </div>
    </div>
  )
}
