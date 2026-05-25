"""
IoT Monitoring Platform - Backend API
FastAPI application for IoT device management and metrics tracking
"""

from fastapi import FastAPI, HTTPException, Depends, status
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from sqlalchemy.orm import Session
import logging
from datetime import datetime, timedelta
from typing import List
import os
from contextlib import asynccontextmanager

from app.database import engine, get_db, Base
from app.models import Device, Metric, Alert
from app.schemas import (
    DeviceCreate, DeviceUpdate, DeviceResponse,
    MetricCreate, MetricResponse,
    HealthResponse, AlertResponse
)
from app.routers import devices, metrics, health

# Configure logging
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

# Environment variables
DATABASE_URL = os.getenv("DATABASE_URL", "postgresql://postgres:password@localhost/iot_platform")
ENVIRONMENT = os.getenv("ENVIRONMENT", "development")
LOG_LEVEL = os.getenv("LOG_LEVEL", "INFO")

# Create tables
Base.metadata.create_all(bind=engine)


@asynccontextmanager
async def lifespan(app: FastAPI):
    """Application lifecycle management"""
    # Startup
    logger.info(f"Starting IoT Platform API in {ENVIRONMENT} mode")
    logger.info(f"Database: {DATABASE_URL}")
    yield
    # Shutdown
    logger.info("Shutting down IoT Platform API")


# Create FastAPI application
app = FastAPI(
    title="IoT Monitoring Platform API",
    description="API for managing IoT devices and metrics",
    version="1.0.0",
    docs_url="/api/docs",
    openapi_url="/api/openapi.json",
    lifespan=lifespan
)

# Configure CORS
origins = [
    "http://localhost",
    "http://localhost:3000",
    "http://localhost:8080",
    os.getenv("FRONTEND_URL", "http://localhost:3000"),
]

app.add_middleware(
    CORSMiddleware,
    allow_origins=origins,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


# Include routers
app.include_router(health.router, prefix="/api/v1", tags=["health"])
app.include_router(devices.router, prefix="/api/v1", tags=["devices"])
app.include_router(metrics.router, prefix="/api/v1", tags=["metrics"])


# Root endpoint
@app.get("/", tags=["root"])
async def root():
    """Root endpoint"""
    return {
        "message": "IoT Monitoring Platform API",
        "version": "1.0.0",
        "environment": ENVIRONMENT,
        "docs": "/api/docs"
    }


# Health check endpoint (detailed)
@app.get("/health/detailed", tags=["health"], response_model=dict)
async def health_detailed(db: Session = Depends(get_db)):
    """Detailed health check including database connectivity"""
    try:
        # Check database connection
        db.execute("SELECT 1")
        db_status = "healthy"
    except Exception as e:
        logger.error(f"Database health check failed: {str(e)}")
        db_status = "unhealthy"
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Database connection failed"
        )

    return {
        "status": "healthy",
        "timestamp": datetime.utcnow().isoformat(),
        "environment": ENVIRONMENT,
        "database": db_status,
        "uptime": "available"
    }


# Metrics summary endpoint
@app.get("/api/v1/analytics/summary", tags=["analytics"])
async def get_summary(db: Session = Depends(get_db)):
    """Get summary statistics"""
    try:
        # Get total devices
        total_devices = db.query(Device).count()
        active_devices = db.query(Device).filter(
            Device.status == "active"
        ).count()

        # Get recent metrics count
        last_hour = datetime.utcnow() - timedelta(hours=1)
        recent_metrics = db.query(Metric).filter(
            Metric.timestamp >= last_hour
        ).count()

        # Get active alerts
        active_alerts = db.query(Alert).filter(
            Alert.acknowledged == False
        ).count()

        return {
            "total_devices": total_devices,
            "active_devices": active_devices,
            "inactive_devices": total_devices - active_devices,
            "recent_metrics": recent_metrics,
            "active_alerts": active_alerts,
            "timestamp": datetime.utcnow().isoformat()
        }
    except Exception as e:
        logger.error(f"Error getting summary: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Error retrieving summary statistics"
        )


# Metrics trends endpoint
@app.get("/api/v1/analytics/trends", tags=["analytics"])
async def get_trends(hours: int = 24, db: Session = Depends(get_db)):
    """Get metrics trends for specified period"""
    try:
        start_time = datetime.utcnow() - timedelta(hours=hours)

        # Get metrics grouped by metric_type
        metrics = db.query(Metric).filter(
            Metric.timestamp >= start_time
        ).all()

        # Group and aggregate
        trends = {}
        for metric in metrics:
            if metric.metric_type not in trends:
                trends[metric.metric_type] = {
                    "count": 0,
                    "avg_value": 0,
                    "min_value": float('inf'),
                    "max_value": float('-inf'),
                    "values": []
                }

            trends[metric.metric_type]["count"] += 1
            trends[metric.metric_type]["values"].append(metric.value)
            trends[metric.metric_type]["min_value"] = min(
                trends[metric.metric_type]["min_value"],
                metric.value
            )
            trends[metric.metric_type]["max_value"] = max(
                trends[metric.metric_type]["max_value"],
                metric.value
            )

        # Calculate averages
        for metric_type in trends:
            values = trends[metric_type]["values"]
            if values:
                trends[metric_type]["avg_value"] = sum(values) / len(values)
            del trends[metric_type]["values"]

        return {
            "period_hours": hours,
            "trends": trends,
            "timestamp": datetime.utcnow().isoformat()
        }
    except Exception as e:
        logger.error(f"Error getting trends: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Error retrieving trends"
        )


# Error handlers
@app.exception_handler(HTTPException)
async def http_exception_handler(request, exc):
    """Custom HTTP exception handler"""
    logger.error(f"HTTP Exception: {exc.detail}")
    return JSONResponse(
        status_code=exc.status_code,
        content={"detail": exc.detail}
    )


@app.exception_handler(Exception)
async def general_exception_handler(request, exc):
    """General exception handler"""
    logger.error(f"Unhandled exception: {str(exc)}")
    return JSONResponse(
        status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
        content={"detail": "Internal server error"}
    )


if __name__ == "__main__":
    import uvicorn

    port = int(os.getenv("PORT", "8000"))
    reload = ENVIRONMENT == "development"

    uvicorn.run(
        "app.main:app",
        host="0.0.0.0",
        port=port,
        reload=reload,
        log_level=LOG_LEVEL.lower()
    )
