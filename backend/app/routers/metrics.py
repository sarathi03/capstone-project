"""
Metrics endpoints
"""

from fastapi import APIRouter, Depends, HTTPException, status, Query
from sqlalchemy.orm import Session
from datetime import datetime, timedelta
import logging

from app.database import get_db
from app.models import Device, Metric, Alert
from app.schemas import MetricCreate, MetricResponse

router = APIRouter(prefix="/metrics")
logger = logging.getLogger(__name__)


@router.post("", response_model=MetricResponse, status_code=status.HTTP_201_CREATED)
async def record_metric(metric: MetricCreate, db: Session = Depends(get_db)):
    """Record a new metric"""
    try:
        # Verify device exists
        device = db.query(Device).filter(Device.id == metric.device_id).first()
        if not device:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail=f"Device with ID {metric.device_id} not found"
            )

        db_metric = Metric(
            device_id=metric.device_id,
            metric_type=metric.metric_type,
            value=metric.value,
            unit=metric.unit,
            timestamp=datetime.utcnow()
        )
        db.add(db_metric)

        # Update device last_seen
        device.last_seen = datetime.utcnow()

        db.commit()
        db.refresh(db_metric)
        logger.info(f"Metric recorded: {metric.device_id} - {metric.metric_type}")
        return db_metric
    except HTTPException:
        raise
    except Exception as e:
        db.rollback()
        logger.error(f"Error recording metric: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Error recording metric"
        )


@router.get("", tags=["metrics"])
async def list_metrics(
    skip: int = Query(0, ge=0),
    limit: int = Query(10, ge=1, le=100),
    device_id: int = Query(None),
    metric_type: str = Query(None),
    hours: int = Query(24, ge=1),
    db: Session = Depends(get_db)
):
    """
    List metrics with optional filtering

    Query parameters:
    - skip: Number of records to skip
    - limit: Number of records to return (max 100)
    - device_id: Filter by device ID
    - metric_type: Filter by metric type
    - hours: Get metrics from last N hours
    """
    try:
        start_time = datetime.utcnow() - timedelta(hours=hours)
        query = db.query(Metric).filter(Metric.timestamp >= start_time)

        # Apply filters
        if device_id:
            query = query.filter(Metric.device_id == device_id)
        if metric_type:
            query = query.filter(Metric.metric_type == metric_type)

        # Get total count
        total = query.count()

        # Apply pagination and ordering
        metrics = query.order_by(Metric.timestamp.desc()).offset(skip).limit(limit).all()

        return {
            "total": total,
            "page": skip // limit + 1,
            "per_page": limit,
            "period_hours": hours,
            "items": [metric.to_dict() for metric in metrics]
        }
    except Exception as e:
        logger.error(f"Error listing metrics: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Error retrieving metrics"
        )


@router.get("/{metric_id}", response_model=MetricResponse)
async def get_metric(metric_id: int, db: Session = Depends(get_db)):
    """Get metric by ID"""
    try:
        metric = db.query(Metric).filter(Metric.id == metric_id).first()
        if not metric:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail=f"Metric with ID {metric_id} not found"
            )
        return metric
    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Error getting metric: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Error retrieving metric"
        )


@router.get("/device/{device_id}/stats", tags=["metrics"])
async def get_device_stats(
    device_id: int,
    hours: int = Query(24, ge=1),
    metric_type: str = Query(None),
    db: Session = Depends(get_db)
):
    """Get statistics for device metrics"""
    try:
        # Verify device exists
        device = db.query(Device).filter(Device.id == device_id).first()
        if not device:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail=f"Device with ID {device_id} not found"
            )

        start_time = datetime.utcnow() - timedelta(hours=hours)
        query = db.query(Metric).filter(
            Metric.device_id == device_id,
            Metric.timestamp >= start_time
        )

        if metric_type:
            query = query.filter(Metric.metric_type == metric_type)

        metrics = query.all()

        if not metrics:
            return {
                "device_id": device_id,
                "metric_type": metric_type,
                "count": 0,
                "avg_value": None,
                "min_value": None,
                "max_value": None,
                "period_hours": hours
            }

        values = [m.value for m in metrics]
        return {
            "device_id": device_id,
            "metric_type": metric_type,
            "count": len(metrics),
            "avg_value": sum(values) / len(values),
            "min_value": min(values),
            "max_value": max(values),
            "period_hours": hours
        }
    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Error getting device stats: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Error retrieving device statistics"
        )


@router.delete("/{metric_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_metric(metric_id: int, db: Session = Depends(get_db)):
    """Delete a metric (for testing/cleanup)"""
    try:
        metric = db.query(Metric).filter(Metric.id == metric_id).first()
        if not metric:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail=f"Metric with ID {metric_id} not found"
            )

        db.delete(metric)
        db.commit()
        logger.info(f"Metric deleted: {metric_id}")
    except HTTPException:
        raise
    except Exception as e:
        db.rollback()
        logger.error(f"Error deleting metric: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Error deleting metric"
        )


@router.get("/device/{device_id}/latest", tags=["metrics"])
async def get_latest_metrics(device_id: int, db: Session = Depends(get_db)):
    """Get latest metric of each type for a device"""
    try:
        # Verify device exists
        device = db.query(Device).filter(Device.id == device_id).first()
        if not device:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail=f"Device with ID {device_id} not found"
            )

        # Get all unique metric types for this device
        metric_types = db.query(Metric.metric_type).distinct().filter(
            Metric.device_id == device_id
        ).all()

        latest_metrics = {}
        for (metric_type,) in metric_types:
            metric = db.query(Metric).filter(
                Metric.device_id == device_id,
                Metric.metric_type == metric_type
            ).order_by(Metric.timestamp.desc()).first()

            if metric:
                latest_metrics[metric_type] = metric.to_dict()

        return {
            "device_id": device_id,
            "latest_metrics": latest_metrics,
            "timestamp": datetime.utcnow().isoformat()
        }
    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Error getting latest metrics: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Error retrieving latest metrics"
        )
