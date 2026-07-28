/**
 * LocationSim Electron 主进程
 * 负责窗口管理、系统托盘、后端服务生命周期
 */

const { app, BrowserWindow, Tray, Menu, nativeImage, dialog, shell } = require('electron')
const path = require('path')
const { spawn } = require('child_process')
const http = require('http')

// ---- 配置 ----
const isDev = process.env.NODE_ENV === 'development'
const BACKEND_PORT = 9898
const FRONTEND_PORT = 3000
const BACKEND_HOST = `http://127.0.0.1:${BACKEND_PORT}`

let mainWindow = null
let tray = null
let backendProcess = null
let isQuitting = false

// ---- 窗口创建 ----
function createMainWindow() {
  mainWindow = new BrowserWindow({
    width: 1280,
    height: 820,
    minWidth: 960,
    minHeight: 640,
    title: 'LocationSim - iOS 定位模拟器',
    icon: path.join(__dirname, 'assets', 'icon.png'),
    backgroundColor: '#0a0a0a',
    titleBarStyle: 'hiddenInset', // macOS 风格标题栏
    vibrancy: 'dark',
    webPreferences: {
      nodeIntegration: false,
      contextIsolation: true,
      preload: path.join(__dirname, 'preload.js'),
    },
  })

  // 开发模式加载 Vite dev server，生产模式加载打包产物
  if (isDev) {
    mainWindow.loadURL(`http://localhost:${FRONTEND_PORT}`)
    mainWindow.webContents.openDevTools({ mode: 'detach' })
  } else {
    mainWindow.loadFile(path.join(__dirname, '..', 'frontend', 'dist', 'index.html'))
  }

  mainWindow.on('close', (e) => {
    if (!isQuitting) {
      e.preventDefault()
      mainWindow.hide() // 关闭时隐藏到托盘
    }
  })

  mainWindow.on('closed', () => {
    mainWindow = null
  })
}

// ---- 系统托盘 ----
function createTray() {
  // 创建一个 16x16 的简单图标
  const icon = nativeImage.createEmpty()
  tray = new Tray(icon)

  const contextMenu = Menu.buildFromTemplate([
    {
      label: '显示主窗口',
      click: () => {
        if (mainWindow) {
          mainWindow.show()
          mainWindow.focus()
        }
      },
    },
    { type: 'separator' },
    {
      label: '停止定位模拟',
      click: async () => {
        try {
          await fetch(`${BACKEND_HOST}/api/location/stop`, { method: 'POST' })
        } catch {}
      },
    },
    { type: 'separator' },
    {
      label: '关于 LocationSim',
      click: () => {
        dialog.showMessageBox(mainWindow, {
          type: 'info',
          title: '关于 LocationSim',
          message: 'LocationSim v1.0.0',
          detail: 'iOS 定位模拟器\n基于 pymobiledevice3\n需要 iOS 设备开启开发者模式并通过 USB 连接',
        })
      },
    },
    {
      label: '退出',
      click: () => {
        isQuitting = true
        app.quit()
      },
    },
  ])

  tray.setToolTip('LocationSim - iOS 定位模拟器')
  tray.setContextMenu(contextMenu)

  tray.on('click', () => {
    if (mainWindow) {
      mainWindow.isVisible() ? mainWindow.hide() : mainWindow.show()
    }
  })
}

// ---- 后端管理 ----
function startBackend() {
  const pythonCmd = process.platform === 'win32' ? 'python' : 'python3'
  const backendDir = path.join(__dirname, '..', 'backend')

  backendProcess = spawn(pythonCmd, ['server.py'], {
    cwd: backendDir,
    env: {
      ...process.env,
      LOCATIONSIM_HOST: '127.0.0.1',
      LOCATIONSIM_PORT: String(BACKEND_PORT),
      LOCATIONSIM_DEV: isDev ? 'true' : 'false',
    },
    stdio: ['ignore', 'pipe', 'pipe'],
  })

  backendProcess.stdout.on('data', (data) => {
    console.log(`[Backend] ${data.toString().trim()}`)
  })

  backendProcess.stderr.on('data', (data) => {
    console.error(`[Backend Error] ${data.toString().trim()}`)
  })

  backendProcess.on('error', (err) => {
    console.error('[Backend] Failed to start:', err.message)
    dialog.showErrorBox('后端服务启动失败', `无法启动 Python 后端服务:\n${err.message}\n\n请确保已安装 Python 3.9+ 和必要的依赖包。`)
  })

  backendProcess.on('close', (code) => {
    console.log(`[Backend] Process exited with code ${code}`)
    if (!isQuitting) {
      // 意外退出，尝试重启
      console.log('[Backend] Restarting in 3 seconds...')
      setTimeout(startBackend, 3000)
    }
  })
}

function stopBackend() {
  if (backendProcess) {
    backendProcess.kill('SIGTERM')
    // Windows 上 SIGTERM 可能无效
    setTimeout(() => {
      if (backendProcess && !backendProcess.killed) {
        backendProcess.kill('SIGKILL')
      }
    }, 3000)
  }
}

// ---- 等待后端就绪 ----
async function waitForBackend(maxRetries = 30, interval = 1000) {
  for (let i = 0; i < maxRetries; i++) {
    try {
      await new Promise((resolve, reject) => {
        const req = http.get(`${BACKEND_HOST}/api/health`, (res) => {
          if (res.statusCode === 200) resolve()
          else reject(new Error(`HTTP ${res.statusCode}`))
        })
        req.on('error', reject)
        req.setTimeout(2000, () => { req.destroy(); reject(new Error('timeout')) })
      })
      console.log('[Main] Backend is ready')
      return true
    } catch {
      await new Promise((r) => setTimeout(r, interval))
    }
  }
  console.error('[Main] Backend failed to start')
  return false
}

// ---- 应用生命周期 ----
app.whenReady().then(async () => {
  // 启动后端
  startBackend()
  await waitForBackend()

  // 创建窗口和托盘
  createMainWindow()
  createTray()

  app.on('activate', () => {
    // macOS: 点击 dock 图标时重新创建窗口
    if (BrowserWindow.getAllWindows().length === 0) {
      createMainWindow()
    } else if (mainWindow) {
      mainWindow.show()
    }
  })
})

app.on('window-all-closed', () => {
  // macOS 不退出应用（托盘模式）
  if (process.platform !== 'darwin') {
    // 保持运行在托盘
  }
})

app.on('before-quit', () => {
  isQuitting = true
  stopBackend()
})

// ---- 安全处理未捕获异常 ----
process.on('uncaughtException', (err) => {
  console.error('[Main] Uncaught exception:', err)
})
