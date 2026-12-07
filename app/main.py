"""Point d'entrée de l'application.

Lancement :  uvicorn app.main:app --reload
"""
from contextlib import asynccontextmanager

from fastapi import FastAPI, Request
from fastapi.responses import RedirectResponse
from fastapi.staticfiles import StaticFiles
from starlette.middleware.sessions import SessionMiddleware

from app.config import BASE_DIR, SECRET_KEY
from app.database import init_db
from app.routers import auth, bons, garde, referentiels, registre
from app.web import AccesRefuse, NonConnecte, rendre


def creer_app(initialiser_base: bool = True) -> FastAPI:
    @asynccontextmanager
    async def cycle_de_vie(_app):
        if initialiser_base:
            init_db()  # crée les tables au démarrage si besoin
        yield

    app = FastAPI(title="Gestion des sorties de déchets – Neuwerk Maroc", docs_url="/api/docs", redoc_url=None,
                  lifespan=cycle_de_vie)
    app.add_middleware(SessionMiddleware, secret_key=SECRET_KEY, same_site="lax", max_age=12 * 3600)
    app.mount("/static", StaticFiles(directory=str(BASE_DIR / "app" / "static")), name="static")

    @app.exception_handler(NonConnecte)
    async def _non_connecte(request: Request, exc):
        return RedirectResponse(f"/login?suivant={request.url.path}", status_code=303)

    @app.exception_handler(AccesRefuse)
    async def _acces_refuse(request: Request, exc):
        return rendre(request, "erreur.html", None, titre="Accès refusé",
                      message="Votre rôle ne permet pas d'accéder à cette page.")

    for r in (auth, bons, garde, referentiels, registre):
        app.include_router(r.router)

    return app


app = creer_app()
