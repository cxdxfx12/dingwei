import React, { useState } from 'react'

export default function Favorites({
  favorites,
  onSelect,
  onAdd,
  onDelete,
  currentPosition,
}) {
  const [showAdd, setShowAdd] = useState(false)
  const [newName, setNewName] = useState('')

  function handleAdd() {
    if (!newName.trim()) return
    if (!currentPosition) return

    onAdd(newName.trim(), currentPosition.lat, currentPosition.lon)
    setNewName('')
    setShowAdd(false)
  }

  return (
    <div className="panel">
      <div
        style={{
          display: 'flex',
          justifyContent: 'space-between',
          alignItems: 'center',
          marginBottom: 12,
        }}
      >
        <div className="panel-title" style={{ marginBottom: 0 }}>⭐ 收藏夹</div>
        <button
          className="btn btn-ghost btn-sm"
          onClick={() => setShowAdd(!showAdd)}
        >
          {showAdd ? '✕ 取消' : '＋ 添加'}
        </button>
      </div>

      {/* 添加收藏表单 */}
      {showAdd && (
        <div
          style={{
            padding: 12,
            background: 'var(--bg-primary)',
            borderRadius: 'var(--radius-sm)',
            marginBottom: 8,
          }}
        >
          <input
            className="input"
            type="text"
            placeholder="收藏名称..."
            value={newName}
            onChange={(e) => setNewName(e.target.value)}
            onKeyDown={(e) => e.key === 'Enter' && handleAdd()}
            autoFocus
            style={{ marginBottom: 8 }}
          />
          {currentPosition ? (
            <div style={{ fontSize: 11, color: 'var(--text-tertiary)', marginBottom: 8 }}>
              位置: {currentPosition.lat.toFixed(6)}, {currentPosition.lon.toFixed(6)}
            </div>
          ) : (
            <div style={{ fontSize: 11, color: 'var(--warning)', marginBottom: 8 }}>
              ⚠️ 请先在地图上点击选择一个位置
            </div>
          )}
          <button
            className="btn btn-primary btn-sm btn-block"
            onClick={handleAdd}
            disabled={!newName.trim() || !currentPosition}
          >
            保存收藏
          </button>
        </div>
      )}

      {/* 收藏列表 */}
      {favorites.length === 0 ? (
        <div className="empty-state">
          <div className="empty-state-icon">⭐</div>
          <div className="empty-state-text">
            还没有收藏地点<br />
            点击地图选择位置后添加
          </div>
        </div>
      ) : (
        favorites.map((fav) => (
          <div
            key={fav.id}
            className="fav-item"
            onClick={() => onSelect(fav)}
          >
            <div className="fav-icon">{fav.icon || '📍'}</div>
            <div className="fav-info">
              <div className="fav-name">{fav.name}</div>
              <div className="fav-coords">
                {fav.latitude?.toFixed(4)}, {fav.longitude?.toFixed(4)}
              </div>
            </div>
            <button
              className="fav-delete"
              onClick={(e) => {
                e.stopPropagation()
                onDelete(fav.id)
              }}
              title="删除"
            >
              ✕
            </button>
          </div>
        ))
      )}
    </div>
  )
}
