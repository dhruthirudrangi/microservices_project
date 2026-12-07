from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..database import get_db
from ..dependencies import require_driver
from ..models import Driver
from ..schemas import AvailabilityRequest, DriverCreate


router = APIRouter(prefix="/drivers", tags=["Drivers"])


@router.post("/profile", status_code=status.HTTP_201_CREATED)
def create_profile(payload: DriverCreate, db: Session = Depends(get_db), auth: dict = Depends(require_driver)):
    existing = db.scalar(select(Driver).where(Driver.user_id == int(auth["sub"])))
    if existing:
        raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail="Driver profile already exists")
    if db.scalar(select(Driver).where(Driver.vehicle_number == payload.vehicle_number.upper())):
        raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail="Vehicle number already registered")
    driver = Driver(
        user_id=int(auth["sub"]),
        vehicle_type=payload.vehicle_type,
        vehicle_number=payload.vehicle_number.upper(),
    )
    db.add(driver)
    db.commit()
    db.refresh(driver)
    return driver


@router.get("/profile")
def get_profile(db: Session = Depends(get_db), auth: dict = Depends(require_driver)):
    driver = db.scalar(select(Driver).where(Driver.user_id == int(auth["sub"])))
    if not driver:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Driver profile not found")
    return driver


@router.put("/availability")
def set_availability(payload: AvailabilityRequest, db: Session = Depends(get_db), auth: dict = Depends(require_driver)):
    driver = db.scalar(select(Driver).where(Driver.user_id == int(auth["sub"])))
    if not driver:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Driver profile not found")
    driver.is_available = payload.is_available
    if payload.latitude is not None:
        driver.latitude = payload.latitude
    if payload.longitude is not None:
        driver.longitude = payload.longitude
    db.commit()
    db.refresh(driver)
    return driver
