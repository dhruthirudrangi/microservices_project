from pydantic import BaseModel, EmailStr, Field, model_validator


class RegisterRequest(BaseModel):
    name: str = Field(min_length=2, max_length=100)
    email: EmailStr
    password: str = Field(min_length=8, max_length=128)
    role: str = Field(pattern="^(customer|driver)$")
    vehicle_type: str | None = Field(default=None, max_length=30)
    vehicle_number: str | None = Field(default=None, max_length=30)

    @model_validator(mode="after")
    def validate_driver_vehicle(self):
        if self.role == "driver" and not (self.vehicle_type and self.vehicle_number):
            raise ValueError("Drivers must provide vehicle_type and vehicle_number")
        return self


class LoginRequest(BaseModel):
    email: EmailStr
    password: str


class UserResponse(BaseModel):
    id: int
    name: str
    email: str
    role: str


class AuthResponse(BaseModel):
    access_token: str
    token_type: str = "bearer"
    user: UserResponse
