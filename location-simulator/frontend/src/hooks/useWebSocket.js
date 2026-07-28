import { useEffect, useRef, useCallback, useState } from 'react'

/**
 * WebSocket 连接 Hook
 * 管理与后端的实时通信，自动重连
 */
export function useWebSocket() {
  const wsRef = useRef(null)
  const reconnectTimerRef = useRef(null)
  const listenersRef = useRef(new Map())
  const [connected, setConnected] = useState(false)

  const connect = useCallback(() => {
    const protocol = window.location.protocol === 'https:' ? 'wss:' : 'ws:'
    const wsUrl = `${protocol}//${window.location.host}/ws`

    try {
      const ws = new WebSocket(wsUrl)

      ws.onopen = () => {
        console.log('[WS] Connected')
        setConnected(true)
        // 清除重连定时器
        if (reconnectTimerRef.current) {
          clearTimeout(reconnectTimerRef.current)
          reconnectTimerRef.current = null
        }
      }

      ws.onmessage = (event) => {
        try {
          const message = JSON.parse(event.data)
          const { type, data } = message

          // 通知所有该类型的监听器
          const listeners = listenersRef.current.get(type)
          if (listeners) {
            listeners.forEach((cb) => cb(data))
          }

          // 通知通配符监听器
          const allListeners = listenersRef.current.get('*')
          if (allListeners) {
            allListeners.forEach((cb) => cb(message))
          }
        } catch (e) {
          console.warn('[WS] Failed to parse message:', e)
        }
      }

      ws.onclose = () => {
        console.log('[WS] Disconnected, reconnecting in 3s...')
        setConnected(false)
        wsRef.current = null
        // 自动重连
        reconnectTimerRef.current = setTimeout(connect, 3000)
      }

      ws.onerror = (err) => {
        console.error('[WS] Error:', err)
        ws.close()
      }

      wsRef.current = ws
    } catch (err) {
      console.error('[WS] Connection failed:', err)
      reconnectTimerRef.current = setTimeout(connect, 5000)
    }
  }, [])

  useEffect(() => {
    connect()
    return () => {
      if (reconnectTimerRef.current) {
        clearTimeout(reconnectTimerRef.current)
      }
      if (wsRef.current) {
        wsRef.current.close()
      }
    }
  }, [connect])

  /**
   * 订阅特定类型的消息
   * @param {string} type - 消息类型，'*' 表示所有类型
   * @param {function} callback - 回调函数
   * @returns {function} 取消订阅函数
   */
  const subscribe = useCallback((type, callback) => {
    if (!listenersRef.current.has(type)) {
      listenersRef.current.set(type, new Set())
    }
    listenersRef.current.get(type).add(callback)

    return () => {
      const listeners = listenersRef.current.get(type)
      if (listeners) {
        listeners.delete(callback)
      }
    }
  }, [])

  /**
   * 发送命令到服务器
   */
  const send = useCallback((command) => {
    if (wsRef.current && wsRef.current.readyState === WebSocket.OPEN) {
      wsRef.current.send(JSON.stringify(command))
    }
  }, [])

  return { connected, subscribe, send }
}
