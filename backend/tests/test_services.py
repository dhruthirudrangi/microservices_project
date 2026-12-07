import unittest

from auth_service.app.security import hash_password, verify_password
from ride_service.app.routes.ride_routes import calculate_quote
from ride_service.app.schemas import QuoteRequest


class FareCalculationTests(unittest.TestCase):
    def make_request(self, ride_type: str, distance: float = 10.0) -> QuoteRequest:
        return QuoteRequest(
            pickup_address="RV College of Engineering",
            destination_address="Bangalore Palace",
            pickup_latitude=12.9237,
            pickup_longitude=77.4987,
            destination_latitude=12.9988,
            destination_longitude=77.5921,
            ride_type=ride_type,
            distance_km=distance,
        )

    def test_each_vehicle_type_uses_its_configured_fare_rate(self):
        expected = {
            "bike": 105.0,
            "auto": 135.0,
            "mini": 170.0,
            "sedan": 220.0,
        }
        for ride_type, fare in expected.items():
            with self.subTest(ride_type=ride_type):
                quote = calculate_quote(self.make_request(ride_type))
                self.assertEqual(quote["fare"], fare)
                self.assertEqual(quote["distance_km"], 10.0)

    def test_distance_is_derived_from_coordinates_when_not_supplied(self):
        request = self.make_request("mini")
        request.distance_km = None

        quote = calculate_quote(request)

        self.assertGreater(quote["distance_km"], 0)
        self.assertGreater(quote["estimated_duration_minutes"], 0)


class PasswordHashTests(unittest.TestCase):
    def test_password_hash_verifies_only_the_original_password(self):
        password_hash = hash_password("correct horse battery staple")

        self.assertTrue(verify_password(password_hash, "correct horse battery staple"))
        self.assertFalse(verify_password(password_hash, "incorrect password"))


if __name__ == "__main__":
    unittest.main()
