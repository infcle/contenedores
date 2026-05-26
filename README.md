# Contenedores — Infraestructura de Contenedores

Infraestructura autocontenida para el proyecto **Facturación Electrónica Bolivia**.

## Stack

| Servicio | Estado | Puerto |
|----------|--------|--------|
| **Plane** (PM + Docs + Sprints) | ✅ En setup | 8080 → 80 |
| **GitLab CE** (Repos + CI/CD) | ⏳ Pendiente | — |
| Pipelines CI/CD (tests + QA) | ⏳ Pendiente | — |

## Estructura

```
contenedores/
├── README.md           ← Este archivo
├── .gitignore
├── plane/              ← Configuración de Plane
│   ├── README.md
│   ├── docker-compose.yml
│   └── plane.env
├── gitlab/             ← Futura configuración de GitLab CE
│   └── README.md
└── scripts/            ← Scripts de utilidad
    ├── setup-plane.ps1     ← Descarga e instala Plane
    └── setup-plane.sh      ← Versión Bash
```

## Orden de implementación

1. **Plane** — Project management local (hoy)
2. **GitLab** — Repositorios + CI/CD (próximo paso)
3. **Pipelines** — Tests automatizados por PR/rama

## Requisitos

- Docker Engine + Docker Compose
- Windows (PowerShell) o Linux (bash)
- 4 GB RAM mínimo (8 GB recomendado)
