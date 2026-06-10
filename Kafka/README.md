# Kafka — Stack de Mensajería

Stack Docker Compose para levantar **Apache Kafka + Schema Registry + Kafka UI** local.

## Servicios

| Servicio | Imagen | Puerto | Rol |
|----------|--------|--------|-----|
| **Zookeeper** | `confluentinc/cp-zookeeper:7.4.0` | `2181` | Coordinación del cluster |
| **Broker** | `confluentinc/cp-kafka:7.4.0` | `9092` | Broker Kafka |
| **Schema Registry** | `confluentinc/cp-schema-registry:7.4.0` | `8081` | Registro de schemas Avro |
| **Kafka UI** | `provectuslabs/kafka-ui:latest` | `28080` | Interfaz web de gestión |

## Requisitos

- Docker Engine + Docker Compose
- Red Docker externa `compose-net` (crear si no existe)

## Uso

```bash
# 1. Crear la red compartida si no existe
docker network create compose-net

# 2. Iniciar servicios
docker compose up -d

# 3. Verificar que estén corriendo
docker compose ps

# 4. Abrir Kafka UI
# http://localhost:28080

# 5. Ver logs
docker compose logs -f

# 6. Frenar
docker compose down

# 7. Frenar y eliminar volúmenes (borra datos)
docker compose down -v
```

## Acceso desde otros stacks

Kafka se conecta a la red externa `compose-net`. Otros stacks (como `../plane/`) pueden
comunicarse con el broker usando el hostname interno `broker:29092`.

### Conectar desde aplicación local

```properties
spring.kafka.bootstrap-servers=localhost:9092
spring.kafka.properties.schema.registry.url=http://localhost:8081
```

### Conectar desde otro contenedor

```properties
spring.kafka.bootstrap-servers=broker:29092
spring.kafka.properties.schema.registry.url=http://schema-registry:8081
```

## Kafka UI

La UI de Kafka está disponible en `http://localhost:28080`. Permite:

- Explorar topics y mensajes
- Visualizar schemas registrados
- Monitorear consumers y offsets
- Publicar mensajes de prueba

## Configuración

Las variables principales están en `docker-compose.yml`:

| Variable | Valor | Descripción |
|----------|-------|-------------|
| `KAFKA_ADVERTISED_LISTENERS` | `PLAINTEXT://localhost:9092,PLAINTEXT_INTERNAL://broker:29092` | Listeners interno y externo |
| `KAFKA_OFFSETS_TOPIC_REPLICATION_FACTOR` | `1` | Factor de replicación (single node) |
| `SCHEMA_REGISTRY_KAFKASTORE_BOOTSTRAP_SERVERS` | `PLAINTEXT://broker:29092` | Conexión interna al broker |

> ⚠️ Para desarrollo local con un solo broker, el replication factor debe ser `1`.
> En producción con múltiples brokers, ajustar a `3`.
