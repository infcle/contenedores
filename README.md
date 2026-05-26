# Contenedores — Infraestructura de Contenedores

Infraestructura autocontenida para el proyecto **Facturación Electrónica Bolivia**.

## Stack

| Servicio | Estado | Puerto |
|----------|--------|--------|
| **Plane** (PM + Docs + Sprints) | ✅ Configurado | `localhost:8080` |
| **GitLab CE** (Repos + CI/CD) | ⏳ Pendiente | — |
| Pipelines CI/CD (tests + QA) | ⏳ Pendiente | — |

## Quick Start — Plane

```bash
cd plane
docker compose up -d
```

Y abrís http://localhost:8080. Listo.

## Estructura

```
contenedores/
├── README.md
├── .gitignore
├── plane/
│   ├── README.md          ← Instrucciones detalladas
│   ├── docker-compose.yml ← 11 servicios (Plane v1.3.1)
│   └── plane.env          ← Config personalizada
└── gitlab/
    └── README.md          ← Próximamente
```

## Requisitos

- Docker Engine + Docker Compose
- 4 GB RAM mínimo (8 GB recomendado)
