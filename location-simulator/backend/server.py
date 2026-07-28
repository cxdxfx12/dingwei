"""
LocationSim 后端服务
FastAPI + WebSocket 服务，提供 REST API 和实时状态推送
"""

import asyncio
import json
import logging
import os
from contextlib import asynccontextmanager
from pathlib import Path
from typing import Optional

import uvicorn
from fastapi import FastAPI, WebSocket, WebSocketDisconnect, UploadFile, File, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field

from device_manager import device_manager, iOSDevice
from gpx_parser import parse_gpx, generate_gpx, GPXRoute, Waypoint
from location_sim import (
    LocationSimulator,
    SimulationConfig,
    SimulationMode,
    SimulationState,
)

# ============================================================
# 日志配置
# ============================================================
logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(name)s: %(message)s",
)
logger = logging.getLogger("locationsim-server")

# ============================================================
# WebSocket 连接管理
# ============================================================
class ConnectionManager:
    """管理所有 WebSocket 连接，用于推送实时状态"""

    def __init__(self):
        self._connections: list[WebSocket] = []

    async def connect(self, ws: WebSocket):
        await ws.accept()
        self._connections.append(ws)
        logger.info(f"WebSocket connected, total: {len(self._connections)}")

    def disconnect(self, ws: WebSocket):
        self._connections.remove(ws)
        logger.info(f"WebSocket disconnected, remaining: {len(self._connections)}")

    async def broadcast(self, data: dict):
        """向所有连接的客户端广播消息"""
        message = json.dumps(data, ensure_ascii=False)
        dead = []
        for ws in self._connections:
            try:
                await ws.send_text(message)
            except Exception:
                dead.append(ws)
        for ws in dead:
            self.disconnect(ws)

    @property
    def active_count(self) -> int:
        return len(self._connections)


ws_manager = ConnectionManager()

# ============================================================
# 定位模拟器（需要 device_manager 的 set_location 方法）
# ============================================================
async def _set_device_location(lat: float, lon: float) -> dict:
    """设备定位设置回调"""
    return await device_manager.simulate_location(lat, lon)


location_simulator = LocationSimulator(_set_device_location)


# 当定位模拟器状态变化时，通过 WebSocket 广播
async def _on_sim_state_change(state: dict):
    await ws_manager.broadcast({"type": "simulation_state", "data": state})


location_simulator.on_state_change(_on_sim_state_change)


# ============================================================
# Favs
# ============================================================
# 收藏夹（简单文件存储）
FAVORITES_FILE = Path(__file__).parent / "favorites.json"

def load_favorites() -> list[dict]:
    if FAVORITES_FILE.exists():
        try:
            return json.loads(FAVORITES_FILE.read_text(encoding="utf-8"))
        except Exception:
            return []
    return []

def save_favorites(favorites: list[dict]):
    FAVORITES_FILE.write_text(json.dumps(favorites, ensure_ascii=False, indent=2), encoding="utf-8")


# ============================================================
# Pydantic 模型
# ============================================================
class LocationData(BaseModel):
    latitude: float = Field(..., ge=-90, le=90, description="纬度")
    longitude: float = Field(..., ge=-180, le=180, description="经度")


class TeleportRequest(LocationData):
    pass


class RouteConfig(BaseModel):
    speed: float = Field(5.0, gt=0, le=100, description="移动速度 (m/s)")
    loop: bool = Field(False, description="是否循环播放")
    reverse_on_complete: bool = Field(False, description="到达终点后是否反向")
    update_interval: float = Field(1.0, ge=0.1, le=60, description="更新间隔 (秒)")
    jitter: float = Field(0.0, ge=0, le=50, description="随机抖动范围 (米)")


class RouteRequest(BaseModel):
    waypoints: list[LocationData] = Field(..., min_length=2, description="路线航点")
    name: str = Field("自定义路线", description="路线名称")
    config: RouteConfig = Field(default_factory=RouteConfig)


class DeviceSelectRequest(BaseModel):
    udid: str = Field(..., description="设备 UDID")


class FavoriteAddRequest(BaseModel):
    name: str = Field(..., description="收藏名称")
    latitude: float = Field(..., ge=-90, le=90)
    longitude: float = Field(..., ge=-180, le=180)
    icon: str = Field("📍", description="图标 emoji")


# ============================================================
# FastAPI 应用
# ============================================================
@asynccontextmanager
async def lifespan(app: FastAPI):
    """应用生命周期管理"""
    logger.info("🚀 LocationSim Server starting...")
    # 启动时扫描设备
    await device_manager.scan_devices()
    yield
    # 关闭时清理
    await location_simulator.cleanup()
    logger.info("👋 LocationSim Server stopped")


app = FastAPI(
    title="LocationSim",
    description="iOS 定位模拟器后端服务",
    version="1.0.0",
    lifespan=lifespan,
)

# CORS 配置
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],  # 开发环境允许所有来源
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


# ============================================================
# 设备管理 API
# ============================================================
@app.get("/api/devices")
async def get_devices():
    """获取所有已连接设备"""
    await device_manager.scan_devices()
    devices = await device_manager.get_all_devices()
    return {
        "success": True,
        "devices": devices,
        "active_udid": device_manager.active_device.udid if device_manager.active_device else None,
    }


@app.post("/api/devices/select")
async def select_device(req: DeviceSelectRequest):
    """选择活动设备"""
    device = await device_manager.set_active_device(req.udid)
    if device:
        await ws_manager.broadcast({
            "type": "device_selected",
            "data": device.to_dict(),
        })
        return {"success": True, "device": device.to_dict()}
    return {"success": False, "message": "设备未找到或未连接"}


@app.get("/api/devices/{udid}")
async def get_device_info(udid: str):
    """获取特定设备信息"""
    info = await device_manager.get_device_info(udid)
    if info:
        return {"success": True, "device": info}
    raise HTTPException(status_code=404, detail="设备未找到")


# ============================================================
# 定位模拟 API
# ============================================================
@app.post("/api/location/teleport")
async def teleport(req: TeleportRequest):
    """即时传送定位"""
    result = await location_simulator.teleport(req.latitude, req.longitude)
    await ws_manager.broadcast({"type": "location_changed", "data": result})
    return result


@app.post("/api/location/route")
async def start_route(req: RouteRequest):
    """开始路线模拟"""
    # 构建路线
    waypoints = [
        Waypoint(latitude=wp.latitude, longitude=wp.longitude)
        for wp in req.waypoints
    ]
    route = GPXRoute(name=req.name, waypoints=waypoints)
    route.calculate_stats()

    # 构建配置
    config = SimulationConfig(
        mode=SimulationMode.ROUTE,
        speed=req.config.speed,
        update_interval=req.config.update_interval,
        loop=req.config.loop,
        reverse_on_complete=req.config.reverse_on_complete,
        jitter=req.config.jitter,
    )

    await location_simulator.start_route(route, config)
    return {
        "success": True,
        "message": f"路线模拟已开始: {req.name}",
        "route": route.to_dict(),
    }


@app.post("/api/location/pause")
async def pause_simulation():
    """暂停模拟"""
    return await location_simulator.pause()


@app.post("/api/location/resume")
async def resume_simulation():
    """恢复模拟"""
    return await location_simulator.resume()


@app.post("/api/location/stop")
async def stop_simulation():
    """停止模拟"""
    result = await location_simulator.stop()
    # 同时停止设备的定位模拟
    await device_manager.stop_simulation()
    return result


@app.put("/api/location/speed")
async def set_speed(speed: float):
    """动态调整模拟速度"""
    return await location_simulator.set_speed(speed)


@app.get("/api/location/state")
async def get_simulation_state():
    """获取当前模拟状态"""
    return location_simulator.state.to_dict()


# ============================================================
# 收藏夹 API
# ============================================================
@app.get("/api/favorites")
async def get_favorites():
    """获取所有收藏地点"""
    return {"success": True, "favorites": load_favorites()}


@app.post("/api/favorites")
async def add_favorite(req: FavoriteAddRequest):
    """添加收藏地点"""
    favorites = load_favorites()
    fav = {
        "id": str(int(asyncio.get_event_loop().time() * 1000)),
        "name": req.name,
        "latitude": req.latitude,
        "longitude": req.longitude,
        "icon": req.icon,
    }
    favorites.append(fav)
    save_favorites(favorites)
    await ws_manager.broadcast({"type": "favorites_updated", "data": favorites})
    return {"success": True, "favorite": fav}


@app.delete("/api/favorites/{fav_id}")
async def delete_favorite(fav_id: str):
    """删除收藏地点"""
    favorites = load_favorites()
    favorites = [f for f in favorites if f.get("id") != fav_id]
    save_favorites(favorites)
    await ws_manager.broadcast({"type": "favorites_updated", "data": favorites})
    return {"success": True, "message": "已删除"}


# ============================================================
# GPX 文件 API
# ============================================================
@app.post("/api/gpx/import")
async def import_gpx(file: UploadFile = File(...)):
    """导入 GPX 文件"""
    try:
        content = await file.read()
        content_str = content.decode("utf-8")

        route = parse_gpx(content_str)
        if not route:
            raise HTTPException(status_code=400, detail="无效的 GPX 文件格式")

        return {
            "success": True,
            "route": route.to_dict(),
            "message": f"成功导入路线: {route.name} ({len(route.waypoints)} 个航点)",
        }

    except UnicodeDecodeError:
        raise HTTPException(status_code=400, detail="文件编码错误，请使用 UTF-8")
    except HTTPException:
        raise


@app.post("/api/gpx/export")
async def export_gpx(route_data: RouteRequest):
    """导出路线为 GPX"""
    waypoints = [
        Waypoint(latitude=wp.latitude, longitude=wp.longitude)
        for wp in route_data.waypoints
    ]
    route = GPXRoute(name=route_data.name, waypoints=waypoints)
    gpx_content = generate_gpx(route)

    from fastapi.responses import PlainTextResponse
    return PlainTextResponse(
        content=gpx_content,
        media_type="application/gpx+xml",
        headers={
            "Content-Disposition": f'attachment; filename="{route.name}.gpx"',
        },
    )


# ============================================================
# 系统 API
# ============================================================
@app.get("/api/health")
async def health_check():
    """健康检查"""
    return {
        "status": "ok",
        "ws_connections": ws_manager.active_count,
        "active_device": device_manager.active_device.udid if device_manager.active_device else None,
        "simulation_state": location_simulator.state.state.value,
    }


# ============================================================
# WebSocket 端点
# ============================================================
@app.websocket("/ws")
async def websocket_endpoint(websocket: WebSocket):
    """WebSocket 连接，用于实时推送设备状态和定位数据"""
    await ws_manager.connect(websocket)
    try:
        # 发送当前状态
        await websocket.send_text(json.dumps({
            "type": "connection",
            "data": {"message": "已连接到 LocationSim 服务"},
        }))

        # 发送当前模拟状态
        await websocket.send_text(json.dumps({
            "type": "simulation_state",
            "data": location_simulator.state.to_dict(),
        }))

        # 保持连接，等待客户端消息
        while True:
            try:
                data = await websocket.receive_text()
                msg = json.loads(data)

                # 处理客户端命令
                cmd = msg.get("command")
                if cmd == "ping":
                    await websocket.send_text(json.dumps({"type": "pong"}))

            except json.JSONDecodeError:
                pass

    except WebSocketDisconnect:
        ws_manager.disconnect(websocket)
    except Exception as e:
        logger.error(f"WebSocket error: {e}")
        ws_manager.disconnect(websocket)


# ============================================================
# 启动入口
# ============================================================
def main():
    """启动服务"""
    host = os.getenv("LOCATIONSIM_HOST", "127.0.0.1")
    port = int(os.getenv("LOCATIONSIM_PORT", "9898"))
    reload = os.getenv("LOCATIONSIM_DEV", "").lower() == "true"

    logger.info(f"Starting LocationSim on {host}:{port}")
    uvicorn.run(
        "server:app",
        host=host,
        port=port,
        reload=reload,
        log_level="info",
    )


if __name__ == "__main__":
    main()
