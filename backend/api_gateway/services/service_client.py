from httpx import AsyncClient


class ServiceClient:
    def __init__(self, base_url: str):
        self.base_url = base_url.rstrip("/")

    async def request(self, method: str, path: str, **kwargs):
        async with AsyncClient(timeout=15.0) as client:
            return await client.request(method, f"{self.base_url}{path}", **kwargs)
