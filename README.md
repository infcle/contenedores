# Contenedores — Infraestructura de Contenedores

Infraestructura autocontenida para el proyecto **Facturación Electrónica Bolivia**.

## Stack

| Servicio | Estado | Puerto |
|----------|--------|--------|
| **Plane** (PM + Docs + Sprints) | ✅ Configurado | `localhost:8080` |
| **Kafka** (Broker + Schema Registry + UI) | ✅ Configurado | `9092` / `8081` / `28080` |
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
├── Kafka/
│   ├── README.md          ← Instrucciones detalladas
│   └── docker-compose.yml ← Kafka + Schema Registry + UI
└── gitlab/
    └── README.md          ← Próximamente
```

## Requisitos

- Docker Engine + Docker Compose
- 4 GB RAM mínimo (8 GB recomendado)
