from math import asin, cos, radians, sin, sqrt

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import exists, select, update
from sqlalchemy.orm import Session

from ..database import get_db
from ..dependencies import require_auth
from ..models import Ride, RideLocation, RideRejection
from ..schemas import LocationRequest, QuoteRequest, RideStatusRequest


router = APIRouter(prefix="/rides", tags=["Rides"])
RATES = {"bike": (25.0, 8.0), "auto": (35.0, 10.0), "mini": (50.0, 12.0), "sedan": (70.0, 15.0)}
NEXT_STATUS = {"accepted": "arrived", "arrived": "in_progress", "in_progress": "completed"}


def calculate_quote(payload: QuoteRequest) -> dict:
    lat1, lon1, lat2, lon2 = map(radians, (
        payload.pickup_latitude, payload.pickup_longitude,
        payload.destination_latitude, payload.destination_longitude,
    ))
    dlat, dlon = lat2 - lat1, lon2 - lon1
    a = sin(dlat / 2) ** 2 + cos(lat1) * cos(lat2) * sin(dlon / 2) ** 2
    straight_line_distance = 6371 * 2 * asin(sqrt(a))
    distance = payload.distance_km or straight_line_distance
    base, rate = RATES[payload.ride_type]
    return {
        "distance_km": round(distance, 2),
        "estimated_duration_minutes": round(distance / 25 * 60, 1),
        "fare": round(base + distance * rate, 2),
    }


def require_role(auth: dict, role: str):
    if auth.get("role") != role:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail=f"{role.capitalize()} role required")


def get_customer_ride(ride_id: int, customer_id: int, db: Session) -> Ride:
    ride = db.scalar(select(Ride).where(Ride.id == ride_id, Ride.customer_id == customer_id))
    if not ride:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Ride not found")
    return ride


def get_driver_ride(ride_id: int, driver_id: int, db: Session) -> Ride:
    ride = db.scalar(select(Ride).where(Ride.id == ride_id, Ride.driver_id == driver_id))
    if not ride:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Ride not found")
    return ride


@router.post("/quote")
def quote(payload: QuoteRequest, _auth: dict = Depends(require_auth)):
    return calculate_quote(payload)


@router.post("/book", status_code=status.HTTP_201_CREATED)
def book(payload: QuoteRequest, db: Session = Depends(get_db), auth: dict = Depends(require_auth)):
    require_role(auth, "customer")
    quote_data = calculate_quote(payload)
    ride = Ride(
        customer_id=int(auth["sub"]),
        pickup_address=payload.pickup_address,
        destination_address=payload.destination_address,
        pickup_latitude=payload.pickup_latitude,
        pickup_longitude=payload.pickup_longitude,
        destination_latitude=payload.destination_latitude,
        destination_longitude=payload.destination_longitude,
        ride_type=payload.ride_type,
        distance_km=quote_data["distance_km"],
        estimated_duration_minutes=quote_data["estimated_duration_minutes"],
        fare=quote_data["fare"],
        status="pending",
    )
    db.add(ride)
    db.commit()
    db.refresh(ride)
    return ride


@router.get("/history")
def history(db: Session = Depends(get_db), auth: dict = Depends(require_auth)):
    user_id = int(auth["sub"])
    if auth.get("role") == "driver":
        rides = db.scalars(
            select(Ride).where(Ride.driver_id == user_id).order_by(Ride.id.desc())
        ).all()
    else:
        rides = db.scalars(
            select(Ride).where(Ride.customer_id == user_id).order_by(Ride.id.desc())
        ).all()
    return rides


@router.get("/requests")
def requests(db: Session = Depends(get_db), auth: dict = Depends(require_auth)):
    require_role(auth, "driver")
    rejected = exists(
        select(RideRejection.id).where(
            RideRejection.ride_id == Ride.id,
            RideRejection.driver_id == int(auth["sub"]),
        )
    )
    return db.scalars(
        select(Ride).where(Ride.status == "pending", ~rejected).order_by(Ride.id.asc())
    ).all()


@router.post("/{ride_id}/accept")
def accept_ride(ride_id: int, db: Session = Depends(get_db), auth: dict = Depends(require_auth)):
    require_role(auth, "driver")
    result = db.execute(
        update(Ride)
        .where(Ride.id == ride_id, Ride.status == "pending")
        .values(driver_id=int(auth["sub"]), status="accepted")
    )
    if result.rowcount != 1:
        db.rollback()
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Ride is no longer available",
        )
    db.commit()
    return db.get(Ride, ride_id)


@router.post("/{ride_id}/reject", status_code=status.HTTP_204_NO_CONTENT)
def reject_ride(ride_id: int, db: Session = Depends(get_db), auth: dict = Depends(require_auth)):
    require_role(auth, "driver")
    ride = db.get(Ride, ride_id)
    if not ride or ride.status != "pending":
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Pending ride not found")
    already_rejected = db.scalar(
        select(RideRejection.id).where(
            RideRejection.ride_id == ride_id,
            RideRejection.driver_id == int(auth["sub"]),
        )
    )
    if not already_rejected:
        db.add(RideRejection(ride_id=ride_id, driver_id=int(auth["sub"])))
        db.commit()


@router.get("/{ride_id}")
def ride_details(ride_id: int, db: Session = Depends(get_db), auth: dict = Depends(require_auth)):
    ride = db.get(Ride, ride_id)
    if not ride:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Ride not found")
    user_id = int(auth["sub"])
    if not (
        (auth.get("role") == "customer" and ride.customer_id == user_id)
        or (auth.get("role") == "driver" and ride.driver_id == user_id)
    ):
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Not allowed to view this ride")
    return ride


@router.post("/{ride_id}/cancel")
def cancel_ride(ride_id: int, db: Session = Depends(get_db), auth: dict = Depends(require_auth)):
    require_role(auth, "customer")
    ride = get_customer_ride(ride_id, int(auth["sub"]), db)
    if ride.status not in {"pending", "accepted"}:
        raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail="Ride can no longer be cancelled")
    ride.status = "cancelled"
    db.commit()
    db.refresh(ride)
    return ride


@router.post("/{ride_id}/status")
def update_status(
    ride_id: int,
    payload: RideStatusRequest,
    db: Session = Depends(get_db),
    auth: dict = Depends(require_auth),
):
    require_role(auth, "driver")
    ride = get_driver_ride(ride_id, int(auth["sub"]), db)
    if NEXT_STATUS.get(ride.status) != payload.status:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=f"Cannot move ride from {ride.status} to {payload.status}",
        )
    ride.status = payload.status
    db.commit()
    db.refresh(ride)
    return ride


@router.post("/{ride_id}/location", status_code=status.HTTP_201_CREATED)
def add_location(
    ride_id: int,
    payload: LocationRequest,
    db: Session = Depends(get_db),
    auth: dict = Depends(require_auth),
):
    require_role(auth, "driver")
    ride = get_driver_ride(ride_id, int(auth["sub"]), db)
    if ride.status not in {"accepted", "arrived", "in_progress"}:
        raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail="Ride is not active")
    location = RideLocation(ride_id=ride.id, latitude=payload.latitude, longitude=payload.longitude)
    db.add(location)
    db.commit()
    db.refresh(location)
    return location


@router.get("/{ride_id}/locations")
def locations(ride_id: int, db: Session = Depends(get_db), auth: dict = Depends(require_auth)):
    ride = db.get(Ride, ride_id)
    if not ride:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Ride not found")
    user_id = int(auth["sub"])
    if user_id not in {ride.customer_id, ride.driver_id}:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Not allowed to view ride locations")
    return db.scalars(
        select(RideLocation).where(RideLocation.ride_id == ride_id).order_by(RideLocation.id.asc())
    ).all()
