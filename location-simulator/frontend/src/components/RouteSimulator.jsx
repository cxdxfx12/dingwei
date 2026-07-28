import React from 'react'

export default function RouteSimulator({
  simState,
  waypoints,
  speedPresets,
  currentSpeed,
  onSpeedChange,
  onTeleport,
  onStartRoute,
  onStop,
  onPause,
  onResume,
  onClearRoute,
}) {
  const isRunning = simState.state === 'running'
  const isPaused = simState.state === 'paused'
  const isActive = isRunning || isPaused

  return (
    <div className="panel">
      <div className="panel-title">🎮 路线模拟</div>

      <div className="route-controls">
        {/* 速度预设 */}
        <div style={{ marginBottom: 8 }}>
          <div style={{ fontSize: 12, color: 'var(--text-tertiary)', marginBottom: 6 }}>
            移动速度
          </div>
          <div className="btn-group" style={{ flexWrap: 'wrap' }}>
            {speedPresets.map((preset) => (
              <button
                key={preset.value}
                className={`btn btn-sm ${currentSpeed === preset.value ? 'btn-primary' : 'btn-ghost'}`}
                onClick={() => onSpeedChange(preset.value)}
                disabled={isActive}
              >
                {preset.label}
              </button>
            ))}
          </div>
          <div className="speed-slider-group" style={{ marginTop: 8 }}>
            <input
              type="range"
              className="speed-slider"
              min="0.5"
              max="80"
              step="0.5"
              value={currentSpeed}
              onChange={(e) => onSpeedChange(parseFloat(e.target.value))}
              disabled={isActive}
            />
            <span className="speed-value">{currentSpeed.toFixed(1)} m/s</span>
          </div>
        </div>

        {/* 导航点信息 */}
        <div style={{
          padding: '10px 14px',
          background: 'var(--bg-primary)',
          borderRadius: 'var(--radius-sm)',
          fontSize: 12,
        }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', marginBottom: 4 }}>
            <span style={{ color: 'var(--text-tertiary)' }}>导航点</span>
            <span style={{ fontWeight: 600 }}>{waypoints.length}</span>
          </div>
          {waypoints.length >= 2 && (
            <div style={{ display: 'flex', justifyContent: 'space-between' }}>
              <span style={{ color: 'var(--text-tertiary)' }}>状态</span>
              <span className="route-badge">
                {isActive ? (isPaused ? '⏸ 已暂停' : '▶ 运行中') : '⏹ 待开始'}
              </span>
            </div>
          )}
        </div>

        {/* 模拟进度 */}
        {isActive && simState.progress !== undefined && (
          <div>
            <div style={{ display: 'flex', justifyContent: 'space-between', fontSize: 11, marginBottom: 4 }}>
              <span style={{ color: 'var(--text-tertiary)' }}>进度</span>
              <span style={{ fontWeight: 600, color: 'var(--accent)' }}>{simState.progress}%</span>
            </div>
            <div className="progress-bar">
              <div
                className="progress-bar-fill"
                style={{ width: `${simState.progress}%` }}
              />
            </div>
            <div style={{ display: 'flex', justifyContent: 'space-between', fontSize: 11, marginTop: 4 }}>
              <span style={{ color: 'var(--text-tertiary)' }}>
                ⏱ {Math.floor(simState.elapsed_time || 0)}s
              </span>
              <span style={{ color: 'var(--text-tertiary)' }}>
                📏 {Math.round(simState.remaining_distance || 0)}m 剩余
              </span>
            </div>
          </div>
        )}

        {/* 控制按钮 */}
        <div className="btn-group" style={{ marginTop: 4 }}>
          {!isActive ? (
            <>
              <button
                className="btn btn-primary btn-block"
                onClick={() => onStartRoute(waypoints)}
                disabled={waypoints.length < 2}
              >
                ▶ 开始路线模拟
              </button>
            </>
          ) : (
            <>
              {isRunning ? (
                <button className="btn btn-warning" onClick={onPause} style={{ flex: 1 }}>
                  ⏸ 暂停
                </button>
              ) : (
                <button className="btn btn-success" onClick={onResume} style={{ flex: 1 }}>
                  ▶ 继续
                </button>
              )}
              <button className="btn btn-danger" onClick={onStop} style={{ flex: 1 }}>
                ⏹ 停止
              </button>
            </>
          )}
        </div>

        {/* 清空路线 */}
        {waypoints.length > 0 && !isActive && (
          <button
            className="btn btn-ghost btn-sm btn-block"
            onClick={onClearRoute}
            style={{ marginTop: 4 }}
          >
            🗑 清除路线 ({waypoints.length} 个点)
          </button>
        )}

        {/* 提示 */}
        {waypoints.length === 0 && (
          <div style={{ fontSize: 11, color: 'var(--text-tertiary)', textAlign: 'center', marginTop: 4 }}>
            💡 点击地图添加导航点，至少需要2个点
          </div>
        )}
      </div>
    </div>
  )
}
