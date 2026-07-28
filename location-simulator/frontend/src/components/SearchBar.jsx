import React, { useState, useRef, useEffect, useCallback } from 'react'
import { searchLocation } from '../utils/api'
import debounce from '../utils/debounce'

export default function SearchBar({ onSelect }) {
  const [query, setQuery] = useState('')
  const [results, setResults] = useState([])
  const [loading, setLoading] = useState(false)
  const [showResults, setShowResults] = useState(false)
  const containerRef = useRef(null)

  // 点击外部关闭搜索结果
  useEffect(() => {
    function handleClick(e) {
      if (containerRef.current && !containerRef.current.contains(e.target)) {
        setShowResults(false)
      }
    }
    document.addEventListener('mousedown', handleClick)
    return () => document.removeEventListener('mousedown', handleClick)
  }, [])

  // 防抖搜索
  const debouncedSearch = useCallback(
    debounce(async (q) => {
      if (!q || q.length < 2) {
        setResults([])
        setShowResults(false)
        return
      }
      setLoading(true)
      try {
        const data = await searchLocation(q)
        setResults(data)
        setShowResults(true)
      } catch {
        setResults([])
      } finally {
        setLoading(false)
      }
    }, 500),
    []
  )

  function handleChange(e) {
    const val = e.target.value
    setQuery(val)
    debouncedSearch(val)
  }

  function handleSelect(item) {
    setQuery(item.name)
    setShowResults(false)
    onSelect?.(item)
  }

  function handleKeyDown(e) {
    if (e.key === 'Enter' && results.length > 0) {
      handleSelect(results[0])
    }
  }

  return (
    <div className="search-container" ref={containerRef}>
      <div style={{ position: 'relative' }}>
        <span className="search-icon">🔍</span>
        <input
          className="input search-input"
          type="text"
          placeholder="搜索地点名称或地址..."
          value={query}
          onChange={handleChange}
          onFocus={() => results.length > 0 && setShowResults(true)}
          onKeyDown={handleKeyDown}
        />
        {loading && (
          <span
            style={{
              position: 'absolute',
              right: 12,
              top: '50%',
              transform: 'translateY(-50%)',
              fontSize: 14,
            }}
          >
            ⏳
          </span>
        )}
      </div>

      {showResults && results.length > 0 && (
        <div className="search-results">
          {results.map((item, idx) => (
            <div
              key={idx}
              className="search-result-item"
              onClick={() => handleSelect(item)}
            >
              <div style={{ fontWeight: 600, fontSize: 13 }}>
                {item.name?.split(',')[0] || '未知'}
              </div>
              <div style={{ fontSize: 11, color: 'var(--text-tertiary)', marginTop: 2 }}>
                {item.latitude.toFixed(4)}, {item.longitude.toFixed(4)}
                {item.type && ` · ${item.type}`}
              </div>
            </div>
          ))}
        </div>
      )}

      {showResults && query.length >= 2 && results.length === 0 && !loading && (
        <div className="search-results">
          <div className="search-result-item" style={{ cursor: 'default' }}>
            <div style={{ color: 'var(--text-tertiary)', fontSize: 13 }}>
              未找到匹配的地点
            </div>
          </div>
        </div>
      )}
    </div>
  )
}
