"""
Pydantic schemas for request/response validation
"""

from pydantic import BaseModel, Field, validator
from datetime import datetime
from typing import Optional, List


class HealthResponse(BaseModel):
    """Health check response"""
    status: str
    timestamp: datetime
    environment: str


class DeviceCreate(BaseModel):
    """Device creation request"""
    name: str = Field(..., min_length=1, max_length=255)
    device_type: str = Field(..., min_length=1, max_length=100)
    location: Optional[str] = Field(None, max_length=255)
    description: Optional[str] = Field(None, max_length=500)
    mac_address: Optional[str] = Field(None, max_length=17)

    @validator('mac_address')
    def validate_mac_address(cls, v):
        if v is None:
            return v
        if len(v) != 17 or v.count(':') != 5:
            raise ValueError('Invalid MAC address format')
        return v


class DeviceUpdate(BaseModel):
    """Device update request"""
    name: Optional[str] = Field(None, min_length=1, max_length=255)
    device_type: Optional[str] = Field(None, min_length=1, max_length=100)
    location: Optional[str] = Field(None, max_length=255)
    status: Optional[str] = Field(None)
    description: Optional[str] = Field(None, max_length=500)


class DeviceResponse(BaseModel):
    """Device response"""
    id: int
    name: str
    device_type: str
    location: Optional[str]
    status: str
    description: Optional[str]
    mac_address: Optional[str]
    last_seen: Optional[datetime]
    created_at: datetime
    updated_at: datetime

    class Config:
        from_attributes = True


class MetricCreate(BaseModel):
    """Metric creation request"""
    device_id: int
    metric_type: str = Field(..., min_length=1, max_length=100)
    value: float
    unit: Optional[str] = Field(None, max_length=50)

    @validator('value')
    def validate_value(cls, v):
        if not isinstance(v, (int, float)):
            raise ValueError('Value must be numeric')
        return v


class MetricResponse(BaseModel):
    """Metric response"""
    id: int
    device_id: int
    metric_type: str
    value: float
    unit: Optional[str]
    timestamp: datetime

    class Config:
        from_attributes = True


class AlertResponse(BaseModel):
    """Alert response"""
    id: int
    device_id: int
    alert_type: str
    severity: str
    message: str
    acknowledged: bool
    acknowledged_at: Optional[datetime]
    acknowledged_by: Optional[str]
    created_at: datetime

    class Config:
        from_attributes = True


class DeviceListResponse(BaseModel):
    """List of devices with pagination"""
    total: int
    page: int
    per_page: int
    items: List[DeviceResponse]


class MetricListResponse(BaseModel):
    """List of metrics with pagination"""
    total: int
    page: int
    per_page: int
    items: List[MetricResponse]


class SummaryResponse(BaseModel):
    """Summary statistics response"""
    total_devices: int
    active_devices: int
    inactive_devices: int
    recent_metrics: int
    active_alerts: int
    timestamp: datetime


class ErrorResponse(BaseModel):
    """Error response"""
    status_code: int
    detail: str
    timestamp: datetime


class PaginationParams(BaseModel):
    """Pagination parameters"""
    page: int = Field(1, ge=1)
    per_page: int = Field(10, ge=1, le=100)
