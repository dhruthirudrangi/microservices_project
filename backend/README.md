# Backend

Four independent FastAPI applications:

- API Gateway: port 8000
- Auth Service: port 8001
- Ride Service: port 8002
- Driver Service: port 8003

Copy `.env.example` to `.env`, set `DATABASE_URL`, and replace `JWT_SECRET_KEY` with a random secret shared by all services. The services own separate tables; they can use one Neon database for the demo. To use separate databases, set `AUTH_DATABASE_URL`, `RIDE_DATABASE_URL`, and `DRIVER_DATABASE_URL`.

```powershell
cd backend
.\venv\Scripts\Activate.ps1
uvicorn auth_service.app.main:app --host 0.0.0.0 --port 8001 --reload
uvicorn ride_service.app.main:app --host 0.0.0.0 --port 8002 --reload
uvicorn driver_service.app.main:app --host 0.0.0.0 --port 8003 --reload
uvicorn api_gateway.main:app --host 0.0.0.0 --port 8000 --reload
```

Run each command in its own terminal. Open Swagger UI at `http://127.0.0.1:<port>/docs`.
Binding to `0.0.0.0` permits a phone on the same trusted Wi-Fi to reach the services; restrict firewall access to your private network.

The gateway routes `/auth/*`, `/rides/*`, and `/drivers/*`. Driver request actions are routed to the Ride Service through `/drivers/requests` and `/drivers/requests/{ride_id}/accept|reject`.

Run backend unit tests from this directory with:

```powershell
.\venv\Scripts\python.exe -m unittest discover -s tests -v
```

For Docker Compose, create `backend/.env` from `.env.example` first, then run `docker compose up --build`. This starts local containers and connects them to the configured Neon database; it does not deploy to AWS.
