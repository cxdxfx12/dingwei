"""
iOS 设备管理器
负责发现、连接和管理 iOS 设备，通过 pymobiledevice3 与设备通信
"""

import asyncio
import logging
from dataclasses import dataclass, field
from typing import Optional
from enum import Enum

logger = logging.getLogger(__name__)


class DeviceStatus(Enum):
    CONNECTED = "connected"
    DISCONNECTED = "disconnected"
    SIMULATING = "simulating"
    ERROR = "error"


@dataclass
class iOSDevice:
    """iOS 设备信息"""
    udid: str
    name: str = "Unknown"
    product_type: str = ""       # e.g. iPhone15,2
    ios_version: str = ""
    status: DeviceStatus = DeviceStatus.DISCONNECTED
    connection_type: str = "usb"  # usb | wifi
    current_location: Optional[dict] = None

    def to_dict(self) -> dict:
        return {
            "udid": self.udid,
            "name": self.name,
            "product_type": self.product_type,
            "ios_version": self.ios_version,
            "status": self.status.value,
            "connection_type": self.connection_type,
            "current_location": self.current_location,
        }


class DeviceManager:
    """
    管理所有连接的 iOS 设备
    封装 pymobiledevice3 的设备发现和通信功能
    """

    def __init__(self):
        self._devices: dict[str, iOSDevice] = {}
        self._active_device: Optional[iOSDevice] = None
        self._lock = asyncio.Lock()

    @property
    def active_device(self) -> Optional[iOSDevice]:
        return self._active_device

    async def scan_devices(self) -> list[iOSDevice]:
        """
        扫描所有连接的 iOS 设备
        使用 pymobiledevice3 的 usbmux 协议发现设备
        """
        async with self._lock:
            try:
                from pymobiledevice3.usbmux import list_devices
                from pymobiledevice3.lockdown import create_using_usbmux

                raw_devices = list_devices()
                found_udids = set()

                for raw in raw_devices:
                    udid = raw.serial
                    found_udids.add(udid)

                    if udid not in self._devices:
                        # 新设备
                        device = iOSDevice(udid=udid)
                        try:
                            lockdown = create_using_usbmux(serial=udid)
                            device.name = lockdown.all_values.get("DeviceName", "Unknown")
                            device.product_type = lockdown.all_values.get("ProductType", "")
                            device.ios_version = lockdown.all_values.get("ProductVersion", "")
                            device.status = DeviceStatus.CONNECTED
                            device.connection_type = "usb" if raw.connection_type == "USB" else "wifi"
                        except Exception as e:
                            logger.warning(f"Failed to get device info for {udid}: {e}")
                            device.status = DeviceStatus.ERROR
                        self._devices[udid] = device
                    else:
                        self._devices[udid].status = DeviceStatus.CONNECTED

                # 标记断开连接的设备
                for udid in list(self._devices.keys()):
                    if udid not in found_udids:
                        self._devices[udid].status = DeviceStatus.DISCONNECTED

                return [d for d in self._devices.values() if d.status == DeviceStatus.CONNECTED]

            except ImportError:
                logger.error("pymobiledevice3 not installed. Run: pip install pymobiledevice3")
                return []
            except Exception as e:
                logger.error(f"Device scan failed: {e}")
                return []

    async def set_active_device(self, udid: str) -> Optional[iOSDevice]:
        """设置当前活动设备"""
        async with self._lock:
            device = self._devices.get(udid)
            if device and device.status == DeviceStatus.CONNECTED:
                self._active_device = device
                return device
            return None

    async def simulate_location(
        self,
        latitude: float,
        longitude: float,
        udid: Optional[str] = None,
    ) -> dict:
        """
        在指定设备上模拟定位
        使用 DeveloperDiskImage 的 com.apple.dt.simulatelocation 服务

        Args:
            latitude: 纬度 (-90 ~ 90)
            longitude: 经度 (-180 ~ 180)
            udid: 设备 UDID，不指定则使用活动设备

        Returns:
            {"success": bool, "message": str}
        """
        target_udid = udid or (self._active_device.udid if self._active_device else None)
        if not target_udid:
            return {"success": False, "message": "没有选择目标设备"}

        # 验证坐标范围
        if not (-90 <= latitude <= 90):
            return {"success": False, "message": f"纬度 {latitude} 超出范围 [-90, 90]"}
        if not (-180 <= longitude <= 180):
            return {"success": False, "message": f"经度 {longitude} 超出范围 [-180, 180]"}

        try:
            from pymobiledevice3.services.dvt.instruments.device_info import DeviceInfo
            from pymobiledevice3.lockdown import create_using_usbmux

            lockdown = create_using_usbmux(serial=target_udid)

            # 通过 DVTService 设置模拟定位
            with DeviceInfo(lockdown) as device_info:
                device_info.set_location(latitude, longitude)

            # 更新设备状态
            if target_udid in self._devices:
                self._devices[target_udid].status = DeviceStatus.SIMULATING
                self._devices[target_udid].current_location = {
                    "latitude": latitude,
                    "longitude": longitude,
                }

            logger.info(f"Location set to ({latitude}, {longitude}) on device {target_udid}")
            return {
                "success": True,
                "message": f"定位已设置为 ({latitude:.6f}, {longitude:.6f})",
                "location": {"latitude": latitude, "longitude": longitude},
            }

        except ImportError:
            return {"success": False, "message": "pymobiledevice3 未安装"}
        except Exception as e:
            logger.error(f"Failed to simulate location: {e}")
            return {"success": False, "message": f"定位模拟失败: {str(e)}"}

    async def stop_simulation(self, udid: Optional[str] = None) -> dict:
        """
        停止定位模拟，恢复真实 GPS
        """
        target_udid = udid or (self._active_device.udid if self._active_device else None)
        if not target_udid:
            return {"success": False, "message": "没有选择目标设备"}

        try:
            from pymobiledevice3.lockdown import create_using_usbmux
            from pymobiledevice3.services.dvt.instruments.device_info import DeviceInfo

            lockdown = create_using_usbmux(serial=target_udid)
            with DeviceInfo(lockdown) as device_info:
                device_info.stop_location()

            if target_udid in self._devices:
                self._devices[target_udid].status = DeviceStatus.CONNECTED
                self._devices[target_udid].current_location = None

            return {"success": True, "message": "已恢复真实定位"}
        except Exception as e:
            return {"success": False, "message": f"停止模拟失败: {str(e)}"}

    async def get_device_info(self, udid: str) -> Optional[dict]:
        """获取设备详细信息"""
        device = self._devices.get(udid)
        return device.to_dict() if device else None

    async def get_all_devices(self) -> list[dict]:
        """获取所有设备列表"""
        return [d.to_dict() for d in self._devices.values()]


# 全局单例
device_manager = DeviceManager()
