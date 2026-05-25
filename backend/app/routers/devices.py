"""
Device management endpoints
"""

from fastapi import APIRouter, Depends, HTTPException, status, Query
from sqlalchemy.orm import Session
from sqlalchemy import and_
from datetime import datetime
import logging

from app.database import get_db
from app.models import Device, Metric
from app.schemas import DeviceCreate, DeviceUpdate, DeviceResponse, DeviceListResponse

router = APIRouter(prefix="/devices")
logger = logging.getLogger(__name__)


@router.get("", response_model=DeviceListResponse, tags=["devices"])
async def list_devices(
    skip: int = Query(0, ge=0),
    limit: int = Query(10, ge=1, le=100),
    status: str = Query(None),
    device_type: str = Query(None),
    db: Session = Depends(get_db)
):
    """
    List all devices with optional filtering and pagination

    Query parameters:
    - skip: Number of records to skip (pagination)
    - limit: Number of records to return (max 100)
    - status: Filter by status (active, inactive)
    - device_type: Filter by device type
    """
    try:
        query = db.query(Device)

        # Apply filters
        if status:
            query = query.filter(Device.status == status)
        if device_type:
            query = query.filter(Device.device_type == device_type)

        # Get total count
        total = query.count()

        # Apply pagination
        devices = query.offset(skip).limit(limit).all()

        return {
            "total": total,
            "page": skip // limit + 1,
            "per_page": limit,
            "items": [DeviceResponse.from_orm(device) for device in devices]
        }
    except Exception as e:
        logger.error(f"Error listing devices: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Error retrieving devices"
        )


@router.get("/{device_id}", response_model=DeviceResponse, tags=["devices"])
async def get_device(device_id: int, db: Session = Depends(get_db)):
    """Get device by ID"""
    try:
        device = db.query(Device).filter(Device.id == device_id).first()
        if not device:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail=f"Device with ID {device_id} not found"
            )
        return device
    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Error getting device: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Error retrieving device"
        )


@router.post("", response_model=DeviceResponse, status_code=status.HTTP_201_CREATED)
async def create_device(device: DeviceCreate, db: Session = Depends(get_db)):
    """Create a new device"""
    try:
        # Check for duplicate MAC address
        if device.mac_address:
            existing = db.query(Device).filter(
                Device.mac_address == device.mac_address
            ).first()
            if existing:
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail="Device with this MAC address already exists"
                )

        db_device = Device(
            name=device.name,
            device_type=device.device_type,
            location=device.location,
            description=device.description,
            mac_address=device.mac_address,
            status="active",
            last_seen=datetime.utcnow()
        )
        db.add(db_device)
        db.commit()
        db.refresh(db_device)
        logger.info(f"Device created: {db_device.id} - {device.name}")
        return db_device
    except HTTPException:
        raise
    except Exception as e:
        db.rollback()
        logger.error(f"Error creating device: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Error creating device"
        )


@router.put("/{device_id}", response_model=DeviceResponse)
async def update_device(
    device_id: int,
    device_update: DeviceUpdate,
    db: Session = Depends(get_db)
):
    """Update a device"""
    try:
        db_device = db.query(Device).filter(Device.id == device_id).first()
        if not db_device:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail=f"Device with ID {device_id} not found"
            )

        # Update fields
        if device_update.name:
            db_device.name = device_update.name
        if device_update.device_type:
            db_device.device_type = device_update.device_type
        if device_update.location:
            db_device.location = device_update.location
        if device_update.status:
            db_device.status = device_update.status
        if device_update.description is not None:
            db_device.description = device_update.description

        db_device.updated_at = datetime.utcnow()
        db.commit()
        db.refresh(db_device)
        logger.info(f"Device updated: {device_id}")
        return db_device
    except HTTPException:
        raise
    except Exception as e:
        db.rollback()
        logger.error(f"Error updating device: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Error updating device"
        )


@router.delete("/{device_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_device(device_id: int, db: Session = Depends(get_db)):
    """Delete a device"""
    try:
        db_device = db.query(Device).filter(Device.id == device_id).first()
        if not db_device:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail=f"Device with ID {device_id} not found"
            )

        db.delete(db_device)
        db.commit()
        logger.info(f"Device deleted: {device_id}")
    except HTTPException:
        raise
    except Exception as e:
        db.rollback()
        logger.error(f"Error deleting device: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Error deleting device"
        )


@router.get("/{device_id}/metrics", tags=["devices"])
async def get_device_metrics(
    device_id: int,
    limit: int = Query(100, ge=1, le=1000),
    db: Session = Depends(get_db)
):
    """Get latest metrics for a device"""
    try:
        # Check if device exists
        device = db.query(Device).filter(Device.id == device_id).first()
        if not device:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail=f"Device with ID {device_id} not found"
            )

        # Get latest metrics
        metrics = db.query(Metric).filter(
            Metric.device_id == device_id
        ).order_by(Metric.timestamp.desc()).limit(limit).all()

        return {
            "device_id": device_id,
            "count": len(metrics),
            "metrics": [metric.to_dict() for metric in metrics]
        }
    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Error getting device metrics: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Error retrieving device metrics"
        )


@router.post("/{device_id}/heartbeat", tags=["devices"])
async def device_heartbeat(device_id: int, db: Session = Depends(get_db)):
    """Update device last seen (heartbeat)"""
    try:
        device = db.query(Device).filter(Device.id == device_id).first()
        if not device:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail=f"Device with ID {device_id} not found"
            )

        device.last_seen = datetime.utcnow()
        if device.status == "inactive":
            device.status = "active"
        db.commit()
        return {"status": "ok", "device_id": device_id}
    except HTTPException:
        raise
    except Exception as e:
        db.rollback()
        logger.error(f"Error updating heartbeat: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Error updating heartbeat"
        )
