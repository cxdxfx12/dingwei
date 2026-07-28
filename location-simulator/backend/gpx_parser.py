"""
GPX 文件解析器
支持标准 GPX 格式的路线和航点解析，用于导入/导出定位路线
"""

import xml.etree.ElementTree as ET
from dataclasses import dataclass, field
from datetime import datetime
from typing import Optional
import math


@dataclass
class Waypoint:
    """单个航点"""
    latitude: float
    longitude: float
    elevation: Optional[float] = None
    name: Optional[str] = None
    time: Optional[datetime] = None
    speed: Optional[float] = None  # m/s

    def to_dict(self) -> dict:
        return {
            "latitude": self.latitude,
            "longitude": self.longitude,
            "elevation": self.elevation,
            "name": self.name,
            "time": self.time.isoformat() if self.time else None,
            "speed": self.speed,
        }


@dataclass
class GPXRoute:
    """GPX 路线"""
    name: str = "未命名路线"
    waypoints: list[Waypoint] = field(default_factory=list)
    total_distance: float = 0.0  # 米
    estimated_duration: float = 0.0  # 秒

    def calculate_stats(self):
        """计算路线统计信息"""
        if len(self.waypoints) < 2:
            return

        total_dist = 0.0
        for i in range(1, len(self.waypoints)):
            dist = haversine_distance(
                self.waypoints[i - 1].latitude,
                self.waypoints[i - 1].longitude,
                self.waypoints[i].latitude,
                self.waypoints[i].longitude,
            )
            total_dist += dist

        self.total_distance = total_dist
        # 假设平均步行速度 1.4 m/s
        self.estimated_duration = total_dist / 5.0  # 开车约 5m/s

    def to_dict(self) -> dict:
        return {
            "name": self.name,
            "waypoints": [wp.to_dict() for wp in self.waypoints],
            "total_distance": round(self.total_distance, 1),
            "estimated_duration": round(self.estimated_duration, 1),
            "waypoint_count": len(self.waypoints),
        }


def haversine_distance(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    """
    使用 Haversine 公式计算两点间距离（米）
    """
    R = 6371000  # 地球半径（米）

    phi1 = math.radians(lat1)
    phi2 = math.radians(lat2)
    delta_phi = math.radians(lat2 - lat1)
    delta_lambda = math.radians(lon2 - lon1)

    a = (math.sin(delta_phi / 2) ** 2 +
         math.cos(phi1) * math.cos(phi2) *
         math.sin(delta_lambda / 2) ** 2)
    c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a))

    return R * c


def interpolate_waypoints(
    start: Waypoint,
    end: Waypoint,
    num_points: int = 10,
) -> list[Waypoint]:
    """
    在两点之间线性插值生成中间航点
    用于平滑路线模拟
    """
    points = []
    for i in range(num_points + 1):
        fraction = i / num_points
        lat = start.latitude + (end.latitude - start.latitude) * fraction
        lon = start.longitude + (end.longitude - start.longitude) * fraction

        ele = None
        if start.elevation is not None and end.elevation is not None:
            ele = start.elevation + (end.elevation - start.elevation) * fraction

        points.append(Waypoint(latitude=lat, longitude=lon, elevation=ele))

    return points


def parse_gpx(file_content: str) -> Optional[GPXRoute]:
    """
    解析 GPX XML 内容为路线对象

    Args:
        file_content: GPX 文件的字符串内容

    Returns:
        GPXRoute 对象，解析失败返回 None
    """
    try:
        root = ET.fromstring(file_content)

        # 处理命名空间
        ns = ""
        if "}" in root.tag:
            ns = root.tag.split("}")[0] + "}"

        route = GPXRoute()

        # 获取路线名称
        name_el = root.find(f"{ns}trk/{ns}name") or root.find(f"{ns}rte/{ns}name")
        if name_el is not None and name_el.text:
            route.name = name_el.text

        # 解析航点 - 支持 trkpt, rtept, wpt
        waypoint_elements = []
        waypoint_elements.extend(root.findall(f".//{ns}trkpt"))
        waypoint_elements.extend(root.findall(f".//{ns}rtept"))
        waypoint_elements.extend(root.findall(f".//{ns}wpt"))

        for el in waypoint_elements:
            lat = float(el.attrib.get("lat", 0))
            lon = float(el.attrib.get("lon", 0))

            elev_el = el.find(f"{ns}ele")
            elevation = float(elev_el.text) if elev_el is not None and elev_el.text else None

            name_el = el.find(f"{ns}name")
            wp_name = name_el.text if name_el is not None else None

            time_el = el.find(f"{ns}time")
            wp_time = None
            if time_el is not None and time_el.text:
                try:
                    wp_time = datetime.fromisoformat(time_el.text.replace("Z", "+00:00"))
                except ValueError:
                    pass

            route.waypoints.append(Waypoint(
                latitude=lat,
                longitude=lon,
                elevation=elevation,
                name=wp_name,
                time=wp_time,
            ))

        if len(route.waypoints) >= 2:
            route.calculate_stats()

        return route if route.waypoints else None

    except ET.ParseError as e:
        print(f"GPX parse error: {e}")
        return None
    except Exception as e:
        print(f"Unexpected error parsing GPX: {e}")
        return None


def generate_gpx(route: GPXRoute) -> str:
    """
    将路线对象导出为 GPX XML 字符串
    """
    xml_parts = [
        '<?xml version="1.0" encoding="UTF-8"?>',
        '<gpx version="1.1" creator="LocationSim"',
        '     xmlns="http://www.topografix.com/GPX/1/1"',
        '     xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"',
        '     xsi:schemaLocation="http://www.topografix.com/GPX/1/1',
        '     http://www.topografix.com/GPX/1/1/gpx.xsd">',
        f"  <trk>",
        f"    <name>{route.name}</name>",
        f"    <trkseg>",
    ]

    for wp in route.waypoints:
        xml_parts.append(f'      <trkpt lat="{wp.latitude:.8f}" lon="{wp.longitude:.8f}">')
        if wp.elevation is not None:
            xml_parts.append(f"        <ele>{wp.elevation:.1f}</ele>")
        if wp.name:
            xml_parts.append(f"        <name>{wp.name}</name>")
        xml_parts.append("      </trkpt>")

    xml_parts.extend([
        "    </trkseg>",
        "  </trk>",
        "</gpx>",
    ])

    return "\n".join(xml_parts)
