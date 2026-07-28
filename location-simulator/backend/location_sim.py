"""
定位模拟引擎
支持即时定位切换、路线回放、循环模拟等模式
"""

import asyncio
import logging
from dataclasses import dataclass, field
from enum import Enum
from typing import Optional, Callable

from gpx_parser import GPXRoute, Waypoint, haversine_distance, interpolate_waypoints

logger = logging.getLogger(__name__)


class SimulationMode(Enum):
    TELEPORT = "teleport"       # 即时传送
    ROUTE = "route"             # 沿路线移动
    PATROL = "patrol"           # 往返巡逻
    CIRCLE = "circle"           # 圆形绕圈


class SimulationState(Enum):
    IDLE = "idle"
    RUNNING = "running"
    PAUSED = "paused"
    COMPLETED = "completed"


@dataclass
class SimulationConfig:
    """模拟配置"""
    mode: SimulationMode = SimulationMode.TELEPORT
    speed: float = 5.0                # 移动速度 (m/s)，默认开车
    update_interval: float = 1.0      # 定位更新间隔 (秒)
    loop: bool = False                # 是否循环
    reverse_on_complete: bool = False # 到达终点后反向
    jitter: float = 0.0               # 随机抖动范围 (米)


@dataclass
class SimulationStateData:
    """模拟运行时状态"""
    config: SimulationConfig = field(default_factory=SimulationConfig)
    state: SimulationState = SimulationState.IDLE
    route: Optional[GPXRoute] = None
    current_index: int = 0
    direction: int = 1                # 1=正向, -1=反向
    elapsed_time: float = 0.0
    remaining_distance: float = 0.0
    current_location: Optional[dict] = None

    def to_dict(self) -> dict:
        return {
            "mode": self.config.mode.value,
            "state": self.state.value,
            "speed": self.config.speed,
            "loop": self.config.loop,
            "route_name": self.route.name if self.route else None,
            "progress": self._calculate_progress(),
            "elapsed_time": round(self.elapsed_time, 1),
            "remaining_distance": round(self.remaining_distance, 1),
            "current_location": self.current_location,
            "total_waypoints": len(self.route.waypoints) if self.route else 0,
        }

    def _calculate_progress(self) -> float:
        """计算当前进度百分比"""
        if not self.route or len(self.route.waypoints) < 2:
            return 0.0
        total = len(self.route.waypoints) - 1
        return round(self.current_index / total * 100, 1) if total > 0 else 0.0


class LocationSimulator:
    """
    定位模拟引擎
    支持多种模拟模式，可被前端实时控制
    """

    def __init__(self, location_setter: Callable):
        """
        Args:
            location_setter: 设置设备定位的回调函数
                             async def set_location(lat, lon) -> dict
        """
        self._location_setter = location_setter
        self._sim_state = SimulationStateData()
        self._task: Optional[asyncio.Task] = None
        self._on_state_change: Optional[Callable] = None

    @property
    def state(self) -> SimulationStateData:
        return self._sim_state

    def on_state_change(self, callback: Callable):
        """注册状态变更回调，用于 WebSocket 推送"""
        self._on_state_change = callback

    async def _notify_state(self):
        """通知状态变更"""
        if self._on_state_change:
            try:
                await self._on_state_change(self._sim_state.to_dict())
            except Exception as e:
                logger.error(f"State callback error: {e}")

    async def teleport(self, latitude: float, longitude: float) -> dict:
        """即时传送到指定坐标"""
        self._stop_simulation_task()
        self._sim_state = SimulationStateData()
        self._sim_state.current_location = {
            "latitude": latitude,
            "longitude": longitude,
        }

        result = await self._location_setter(latitude, longitude)
        await self._notify_state()
        return result

    async def start_route(
        self,
        route: GPXRoute,
        config: Optional[SimulationConfig] = None,
    ):
        """
        开始沿路线移动

        Args:
            route: 要执行的路线
            config: 模拟配置（速度、循环等）
        """
        if len(route.waypoints) < 2:
            raise ValueError("路线至少需要2个航点")

        self._stop_simulation_task()
        self._sim_state = SimulationStateData(
            config=config or SimulationConfig(mode=SimulationMode.ROUTE),
            route=route,
            state=SimulationState.RUNNING,
        )

        # 生成平滑插值航点
        self._expand_waypoints()

        self._task = asyncio.create_task(self._run_route_simulation())
        await self._notify_state()

    def _expand_waypoints(self):
        """对航点进行插值，使移动更平滑"""
        if not self._sim_state.route:
            return

        original = self._sim_state.route.waypoints
        expanded = [original[0]]

        for i in range(1, len(original)):
            dist = haversine_distance(
                original[i - 1].latitude,
                original[i - 1].longitude,
                original[i].latitude,
                original[i].longitude,
            )
            # 每N米一个插值点
            points_per_meter = 0.2  # 每5米一个点
            num_extra = max(1, int(dist * points_per_meter))
            expanded.extend(interpolate_waypoints(original[i - 1], original[i], num_extra)[1:])

        self._sim_state.route.waypoints = expanded
        logger.info(f"Route expanded from {len(original)} to {len(expanded)} waypoints")

    async def _run_route_simulation(self):
        """后台任务：沿路线逐点模拟定位"""
        route = self._sim_state.route
        config = self._sim_state.config

        if not route:
            return

        wp_count = len(route.waypoints)
        sim = self._sim_state

        while True:
            if sim.state == SimulationState.PAUSED:
                await asyncio.sleep(0.5)
                continue

            if sim.state != SimulationState.RUNNING:
                break

            wp = route.waypoints[sim.current_index]
            lat, lon = wp.latitude, wp.longitude

            # 添加随机抖动
            import random
            if config.jitter > 0:
                import math
                angle = random.random() * 2 * math.pi
                distance = random.random() * config.jitter
                # 转换为经纬度偏移 (简化计算)
                lat += distance * math.cos(angle) / 111320.0
                lon += distance * math.sin(angle) / (111320.0 * math.cos(math.radians(lat)))

            sim.current_location = {"latitude": lat, "longitude": lon}

            # 设置设备定位
            result = await self._location_setter(lat, lon)
            if not result.get("success"):
                logger.error(f"Failed to set location at waypoint {sim.current_index}")

            # 更新进度
            if sim.current_index < wp_count - 1:
                dist_to_next = haversine_distance(
                    lat, lon,
                    route.waypoints[sim.current_index + 1].latitude,
                    route.waypoints[sim.current_index + 1].longitude,
                )
                # 计算剩余距离
                remaining = 0.0
                for i in range(sim.current_index + 1, wp_count):
                    if i < wp_count:
                        j = min(i + 1, wp_count - 1)
                        remaining += haversine_distance(
                            route.waypoints[i].latitude, route.waypoints[i].longitude,
                            route.waypoints[j].latitude, route.waypoints[j].longitude,
                        )
                sim.remaining_distance = remaining if remaining > 0 else dist_to_next
            else:
                sim.remaining_distance = 0.0

            await self._notify_state()

            # 移动索引
            sim.current_index += sim.direction

            # 到达终点
            if sim.current_index >= wp_count:
                if config.loop:
                    sim.current_index = 0
                    sim.elapsed_time += config.update_interval
                elif config.reverse_on_complete:
                    sim.direction = -1
                    sim.current_index = wp_count - 2
                    sim.elapsed_time += config.update_interval
                else:
                    sim.state = SimulationState.COMPLETED
                    sim.current_index = wp_count - 1
                    await self._notify_state()
                    break

            # 到达起点（反向时）
            elif sim.current_index < 0:
                if config.loop:
                    sim.direction = 1
                    sim.current_index = 0
                else:
                    sim.state = SimulationState.COMPLETED
                    sim.current_index = 0
                    await self._notify_state()
                    break

            # 等待间隔（根据速度动态计算）
            if sim.current_index > 0 and sim.current_index < wp_count:
                prev = route.waypoints[sim.current_index - 1]
                curr = route.waypoints[sim.current_index]
                segment_dist = haversine_distance(
                    prev.latitude, prev.longitude,
                    curr.latitude, curr.longitude,
                )
                wait = segment_dist / max(config.speed, 0.1)
                sim.elapsed_time += wait
            else:
                wait = config.update_interval
                sim.elapsed_time += wait

            await asyncio.sleep(wait)

    async def pause(self) -> dict:
        """暂停模拟"""
        self._sim_state.state = SimulationState.PAUSED
        await self._notify_state()
        return {"success": True, "message": "模拟已暂停"}

    async def resume(self) -> dict:
        """恢复模拟"""
        if self._sim_state.state == SimulationState.PAUSED:
            self._sim_state.state = SimulationState.RUNNING
            await self._notify_state()
            return {"success": True, "message": "模拟已恢复"}
        return {"success": False, "message": "当前状态无法恢复"}

    async def stop(self) -> dict:
        """停止模拟"""
        self._stop_simulation_task()
        self._sim_state = SimulationStateData()
        await self._notify_state()
        return {"success": True, "message": "模拟已停止"}

    async def set_speed(self, speed_ms: float) -> dict:
        """动态调整移动速度"""
        if speed_ms <= 0:
            return {"success": False, "message": "速度必须大于0"}
        if speed_ms > 100:
            return {"success": False, "message": "速度不能超过100 m/s"}

        self._sim_state.config.speed = speed_ms
        return {"success": True, "message": f"速度已设置为 {speed_ms} m/s"}

    def _stop_simulation_task(self):
        """取消后台模拟任务"""
        if self._task and not self._task.done():
            self._task.cancel()
            self._task = None

    async def cleanup(self):
        """清理资源"""
        self._stop_simulation_task()
