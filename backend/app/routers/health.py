"""
Health check endpoints
"""

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session
from datetime import datetime
import logging

from app.database import get_db

router = APIRouter()
logger = logging.getLogger(__name__)


@router.get("/health", tags=["health"])
async def health_check():
    """Basic health check"""
    return {
        "status": "healthy",
        "timestamp": datetime.utcnow().isoformat()
    }


@router.get("/health/live", tags=["health"])
async def liveness_probe():
    """Kubernetes liveness probe - check if container is running"""
    return {
        "status": "alive",
        "timestamp": datetime.utcnow().isoformat()
    }


@router.get("/health/ready", tags=["health"])
async def readiness_probe(db: Session = Depends(get_db)):
    """Kubernetes readiness probe - check if service is ready to accept traffic"""
    try:
        # Check database connectivity
        db.execute("SELECT 1")
        return {
            "status": "ready",
            "database": "connected",
            "timestamp": datetime.utcnow().isoformat()
        }
    except Exception as e:
        logger.error(f"Readiness check failed: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Service not ready - database connection failed"
        )


@router.get("/health/startup", tags=["health"])
async def startup_probe(db: Session = Depends(get_db)):
    """Kubernetes startup probe - check if application has started"""
    try:
        # Verify database connection
        db.execute("SELECT 1")
        return {
            "status": "started",
            "database": "initialized",
            "timestamp": datetime.utcnow().isoformat()
        }
    except Exception as e:
        logger.error(f"Startup check failed: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Application startup failed"
        )
