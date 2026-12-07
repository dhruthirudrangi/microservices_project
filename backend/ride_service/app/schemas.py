from pydantic import BaseModel, Field


class QuoteRequest(BaseModel):
    pickup_address: str = Field(min_length=2, max_length=255)
    destination_address: str = Field(min_length=2, max_length=255)
    pickup_latitude: float = Field(ge=-90, le=90)
    pickup_longitude: float = Field(ge=-180, le=180)
    destination_latitude: float = Field(ge=-90, le=90)
    destination_longitude: float = Field(ge=-180, le=180)
    ride_type: str = Field(pattern="^(bike|auto|mini|sedan)$")
    distance_km: float | None = Field(default=None, gt=0, le=500)


class RideStatusRequest(BaseModel):
    status: str = Field(pattern="^(arrived|in_progress|completed)$")


class LocationRequest(BaseModel):
    latitude: float = Field(ge=-90, le=90)
    longitude: float = Field(ge=-180, le=180)
