
import os
from datetime import datetime, timedelta, timezone
from typing import Annotated

import jwt
from argon2 import PasswordHasher
from argon2.exceptions import VerifyMismatchError
from dotenv import load_dotenv
from fastapi import Depends, FastAPI, Header, HTTPException, status
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, EmailStr, Field
from sqlalchemy import select
from sqlalchemy.orm import Session

from database import Base, engine, get_db
from models import Driver, Ride, User


load_dotenv()
JWT_SECRET = os.getenv("JWT_SECRET_KEY", "development-only-change-this-secret")
JWT_ALGORITHM = "HS256"
ACCESS_TOKEN_MINUTES = 60 * 24
password_hasher = PasswordHasher()

app = FastAPI(
    title="Ride Booking API",
    description="Backend for our ride booking application",
    version="1.0.0",
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


class RegisterRequest(BaseModel):
    name: str = Field(min_length=2, max_length=100)
    email: EmailStr
    password: str = Field(min_length=8, max_length=128)
    role: str = Field(pattern="^(customer|driver)$")
    vehicle_type: str | None = Field(default=None, max_length=30)
    vehicle_number: str | None = Field(default=None, max_length=30)


class LoginRequest(BaseModel):
    email: EmailStr
    password: str


class AuthResponse(BaseModel):
    access_token: str
    token_type: str = "bearer"
    user: dict


class UserResponse(BaseModel):
    id: int
    name: str
    email: str
    role: str


class QuoteRequest(BaseModel):
    pickup_address: str = Field(min_length=2, max_length=255)
    destination_address: str = Field(min_length=2, max_length=255)
    pickup_latitude: float = Field(ge=-90, le=90)
    pickup_longitude: float = Field(ge=-180, le=180)
    destination_latitude: float = Field(ge=-90, le=90)
    destination_longitude: float = Field(ge=-180, le=180)
    ride_type: str = Field(pattern="^(bike|auto|mini|sedan)$")


RIDE_RATES = {
    "bike": (25.0, 8.0),
    "auto": (35.0, 10.0),
    "mini": (50.0, 12.0),
    "sedan": (70.0, 15.0),
}


def haversine_km(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    from math import asin, cos, radians, sin, sqrt

    lat1, lon1, lat2, lon2 = map(radians, (lat1, lon1, lat2, lon2))
    dlat = lat2 - lat1
    dlon = lon2 - lon1
    a = sin(dlat / 2) ** 2 + cos(lat1) * cos(lat2) * sin(dlon / 2) ** 2
    return 6371 * 2 * asin(sqrt(a))


def calculate_quote(payload: QuoteRequest) -> dict:
    distance = haversine_km(
        payload.pickup_latitude,
        payload.pickup_longitude,
        payload.destination_latitude,
        payload.destination_longitude,
    )
    base_fare, rate_per_km = RIDE_RATES[payload.ride_type]
    fare = round(base_fare + distance * rate_per_km, 2)
    duration = round(distance / 25 * 60, 1)
    return {
        "distance_km": round(distance, 2),
        "estimated_duration_minutes": duration,
        "fare": fare,
    }


def create_access_token(user_id: int, role: str) -> str:
    expires = datetime.now(timezone.utc) + timedelta(minutes=ACCESS_TOKEN_MINUTES)
    return jwt.encode(
        {"sub": str(user_id), "role": role, "exp": expires},
        JWT_SECRET,
        algorithm=JWT_ALGORITHM,
    )


def get_current_user(
    authorization: Annotated[str | None, Header()] = None,
    db: Session = Depends(get_db),
) -> User:
    if not authorization or not authorization.startswith("Bearer "):
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Missing bearer token")
    token = authorization.removeprefix("Bearer ").strip()
    try:
        payload = jwt.decode(token, JWT_SECRET, algorithms=[JWT_ALGORITHM])
        user_id = int(payload["sub"])
    except (jwt.PyJWTError, KeyError, ValueError):
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid or expired token")

    user = db.get(User, user_id)
    if not user:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="User not found")
    return user


@app.on_event("startup")
def create_database_tables():
    Base.metadata.create_all(bind=engine)


@app.get("/")
def home():
    return {"message": "Welcome to Ride Booking API!"}


@app.get("/health")
def health_check():
    return {"status": "healthy", "application": "Ride Booking"}


@app.post("/auth/register", response_model=AuthResponse, status_code=status.HTTP_201_CREATED)
def register(payload: RegisterRequest, db: Session = Depends(get_db)):
    if db.scalar(select(User).where(User.email == str(payload.email).lower())):
        raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail="Email already registered")

    user = User(
        name=payload.name.strip(),
        email=str(payload.email).lower(),
        password_hash=password_hasher.hash(payload.password),
        role=payload.role,
    )
    db.add(user)
    db.flush()

    if payload.role == "driver":
        if not payload.vehicle_type or not payload.vehicle_number:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail="vehicle_type and vehicle_number are required for drivers",
            )
        db.add(Driver(
            user_id=user.id,
            vehicle_type=payload.vehicle_type,
            vehicle_number=payload.vehicle_number.upper(),
        ))

    db.commit()
    db.refresh(user)
    token = create_access_token(user.id, user.role)
    return AuthResponse(
        access_token=token,
        user={"id": user.id, "name": user.name, "email": user.email, "role": user.role},
    )


@app.post("/auth/login", response_model=AuthResponse)
def login(payload: LoginRequest, db: Session = Depends(get_db)):
    user = db.scalar(select(User).where(User.email == str(payload.email).lower()))
    if not user:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid email or password")
    try:
        password_hasher.verify(user.password_hash, payload.password)
    except VerifyMismatchError:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid email or password")

    token = create_access_token(user.id, user.role)
    return AuthResponse(
        access_token=token,
        user={"id": user.id, "name": user.name, "email": user.email, "role": user.role},
    )


@app.get("/auth/me", response_model=UserResponse)
def me(user: User = Depends(get_current_user)):
    return UserResponse(id=user.id, name=user.name, email=user.email, role=user.role)


@app.post("/rides/quote")
def quote(payload: QuoteRequest, user: User = Depends(get_current_user)):
    return calculate_quote(payload)


@app.post("/rides")
def create_ride(payload: QuoteRequest, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    if user.role != "customer":
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Only customers can book rides")
    quote = calculate_quote(payload)
    ride = Ride(
        customer_id=user.id,
        pickup_address=payload.pickup_address,
        destination_address=payload.destination_address,
        pickup_latitude=payload.pickup_latitude,
        pickup_longitude=payload.pickup_longitude,
        destination_latitude=payload.destination_latitude,
        destination_longitude=payload.destination_longitude,
        ride_type=payload.ride_type,
        distance_km=quote["distance_km"],
        estimated_duration_minutes=quote["estimated_duration_minutes"],
        fare=quote["fare"],
        status="pending",
    )
    db.add(ride)
    db.commit()
    db.refresh(ride)
    return ride
