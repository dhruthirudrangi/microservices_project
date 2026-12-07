import os

from fastapi import FastAPI, Request, Response
from fastapi.middleware.cors import CORSMiddleware

from api_gateway.services.service_client import ServiceClient

AUTH_URL = os.getenv("AUTH_SERVICE_URL", "http://127.0.0.1:8001")
RIDE_URL = os.getenv("RIDE_SERVICE_URL", "http://127.0.0.1:8002")
DRIVER_URL = os.getenv("DRIVER_SERVICE_URL", "http://127.0.0.1:8003")

app = FastAPI(title="Ride Booking - API Gateway")
app.add_middleware(CORSMiddleware, allow_origins=["*"], allow_methods=["*"], allow_headers=["*"])


@app.api_route("/health", methods=["GET"])
async def health():
    return {"status": "healthy", "service": "gateway"}


@app.api_route("/auth/{path:path}", methods=["GET", "POST", "PUT", "PATCH", "DELETE"])
async def auth_proxy(path: str, request: Request):
    return await proxy(AUTH_URL, f"/auth/{path}", request)


@app.api_route("/rides/{path:path}", methods=["GET", "POST", "PUT", "PATCH", "DELETE"])
async def ride_proxy(path: str, request: Request):
    return await proxy(RIDE_URL, f"/rides/{path}", request)


@app.get("/drivers/requests")
async def available_ride_requests(request: Request):
    return await proxy(RIDE_URL, "/rides/requests", request)


@app.post("/drivers/requests/{ride_id}/accept")
async def accept_ride(ride_id: int, request: Request):
    return await proxy(RIDE_URL, f"/rides/{ride_id}/accept", request)


@app.post("/drivers/requests/{ride_id}/reject")
async def reject_ride(ride_id: int, request: Request):
    return await proxy(RIDE_URL, f"/rides/{ride_id}/reject", request)


@app.api_route("/drivers/{path:path}", methods=["GET", "POST", "PUT", "PATCH", "DELETE"])
async def driver_proxy(path: str, request: Request):
    return await proxy(DRIVER_URL, f"/drivers/{path}", request)


async def proxy(base_url: str, path: str, request: Request) -> Response:
    body = await request.body()
    headers = {
        key: value
        for key, value in request.headers.items()
        if key.lower() in {"authorization", "content-type"}
    }
    upstream = await ServiceClient(base_url).request(
        request.method,
        path,
        params=dict(request.query_params),
        content=body,
        headers=headers,
    )
    return Response(
        content=upstream.content,
        status_code=upstream.status_code,
        media_type=upstream.headers.get("content-type"),
    )
