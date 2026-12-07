from pydantic import BaseModel, Field


class DriverCreate(BaseModel):
    vehicle_type: str = Field(min_length=2, max_length=30)
    vehicle_number: str = Field(min_length=2, max_length=30)


class AvailabilityRequest(BaseModel):
    is_available: bool
    latitude: float | None = Field(default=None, ge=-90, le=90)
    longitude: float | None = Field(default=None, ge=-180, le=180)
