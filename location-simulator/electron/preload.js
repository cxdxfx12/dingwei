/**
 * Electron Preload Script
 * 安全地暴露主进程 API 给渲染进程
 */

const { contextBridge, ipcRenderer } = require('electron')

contextBridge.exposeInMainWorld('electronAPI', {
  // 平台信息
  platform: process.platform,

  // 窗口控制
  minimizeWindow: () => ipcRenderer.send('window-minimize'),
  maximizeWindow: () => ipcRenderer.send('window-maximize'),
  closeWindow: () => ipcRenderer.send('window-close'),

  // 通知
  sendNotification: (title, body) => {
    ipcRenderer.send('notification', { title, body })
  },

  // 文件对话框
  showSaveDialog: (options) => ipcRenderer.invoke('show-save-dialog', options),
  showOpenDialog: (options) => ipcRenderer.invoke('show-open-dialog', options),

  // 应用版本
  getVersion: () => ipcRenderer.invoke('get-version'),

  // 检查更新
  checkForUpdates: () => ipcRenderer.invoke('check-for-updates'),
})
