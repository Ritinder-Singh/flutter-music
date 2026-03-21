from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from slowapi import _rate_limit_exceeded_handler
from slowapi.errors import RateLimitExceeded

from routes.library import router as library_router
from routes.playlists import router as playlists_router
from routes.sync import router as sync_router
from routes.auth import router as auth_router
from routes.import_routes import router as import_router
from routes.system import router as system_router
from services.importer import load_queue, resume_interrupted_jobs
from services.scheduler import start_scheduler, stop_scheduler
from shared_limiter import limiter


@asynccontextmanager
async def lifespan(app: FastAPI):
    load_queue()
    await resume_interrupted_jobs()
    start_scheduler()
    yield
    stop_scheduler()


app = FastAPI(
    title="PixelPod",
    description="Local audio library and iPod sync server.",
    version="0.2.0",
    lifespan=lifespan,
)

app.state.limiter = limiter
app.add_exception_handler(RateLimitExceeded, _rate_limit_exceeded_handler)

# Allow all origins on the local network — this is a self-hosted, LAN-only server.
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
    expose_headers=["Content-Length", "Content-Range", "Accept-Ranges"],
)

app.include_router(library_router)
app.include_router(playlists_router)
app.include_router(sync_router)
app.include_router(auth_router)
app.include_router(import_router)
app.include_router(system_router)


@app.get("/dashboard")
def dashboard():
    return {"status": "ok", "version": "0.2.0"}
