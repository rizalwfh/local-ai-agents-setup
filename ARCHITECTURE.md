# 🏗️ AI Agents Platform - Architecture Overview

This document provides a detailed technical overview of the AI Agents Platform architecture, component interactions, and design decisions.

## 📊 High-Level Architecture

```mermaid
graph TB
    subgraph "External"
        user[User]
        llama1[llama.cpp Server 1]
        llama2[llama.cpp Server 2]
        llama3[llama.cpp Server 3]
    end

    subgraph "Load Balancer Layer"
        nginx[Nginx Reverse Proxy]
    end

    subgraph "Application Layer"
        litellm[LiteLLM Gateway]
        flowise[Flowise AI Builder]
        unstructured[Unstructured API]
        n8n[n8n Workflows]
        promptfoo[Promptfoo Testing]
    end

    subgraph "Data Layer"
        postgres[(PostgreSQL + pgvector)]
        redis[(Redis Cache)]
        minio[MinIO Object Storage]
    end

    subgraph "Monitoring Layer"
        grafana[Grafana Dashboard]
    end

    user --> nginx
    nginx --> litellm
    nginx --> flowise
    nginx --> unstructured
    nginx --> n8n
    nginx --> grafana
    nginx --> minio

    litellm --> llama1
    litellm --> llama2
    litellm --> llama3

    litellm --> postgres
    litellm --> redis
    flowise --> postgres
    flowise --> litellm
    n8n --> postgres
    n8n --> litellm
    grafana --> postgres
    grafana --> redis

    unstructured --> minio
    flowise --> minio
```

## 🧩 Component Architecture

### 1. Load Balancer Layer

#### Nginx Reverse Proxy
- **Role**: Entry point, load balancing, SSL termination
- **Port**: 80 (HTTP), 443 (HTTPS)
- **Features**:
  - Rate limiting (API: 10r/s, UI: 30r/s)
  - Health checks
  - Request/response buffering
  - Gzip compression
  - Security headers

**Configuration:**
```nginx
upstream litellm_backend {
    least_conn;
    server litellm:4000 max_fails=3 fail_timeout=30s;
    keepalive 32;
}
```

### 2. Application Layer

#### LiteLLM Gateway
- **Role**: Unified LLM API gateway
- **Port**: 4000
- **Features**:
  - Multi-model routing
  - Load balancing across llama.cpp instances
  - Rate limiting and quota management
  - Request/response caching
  - Metrics collection

**Architecture:**
```mermaid
graph LR
    client[Client] --> litellm[LiteLLM Gateway]
    litellm --> router[Request Router]
    router --> lb1[Load Balancer 1]
    router --> lb2[Load Balancer 2]
    router --> lb3[Load Balancer 3]
    lb1 --> llama1[llama.cpp:8080]
    lb2 --> llama2[llama.cpp:8081]
    lb3 --> llama3[llama.cpp:8082]

    litellm --> cache[Redis Cache]
    litellm --> db[PostgreSQL]
```

#### Flowise AI Builder
- **Role**: Visual AI agent construction
- **Port**: 3000
- **Features**:
  - Drag-and-drop interface
  - LLM chain building
  - Vector database integration
  - Custom node support
  - Workflow execution

**Data Flow:**
```mermaid
sequenceDiagram
    participant U as User
    participant F as Flowise
    participant L as LiteLLM
    participant V as Vector DB
    participant S as Storage

    U->>F: Create Agent Flow
    F->>V: Store Embeddings
    F->>S: Save Configuration
    U->>F: Execute Flow
    F->>L: LLM Request
    L-->>F: LLM Response
    F->>V: Vector Search
    V-->>F: Relevant Context
    F-->>U: Final Response
```

#### Unstructured API
- **Role**: Document processing and extraction
- **Port**: 8000
- **Features**:
  - Multi-format support (PDF, DOCX, HTML, etc.)
  - Text extraction
  - Structure preservation
  - Metadata extraction

#### n8n Workflows
- **Role**: Business process automation
- **Port**: 5678
- **Features**:
  - Visual workflow builder
  - 400+ integrations
  - Webhook support
  - Scheduled executions
  - Error handling

#### Promptfoo Testing
- **Role**: LLM evaluation and testing
- **Features**:
  - Automated test execution
  - Performance benchmarking
  - Safety evaluation
  - Regression testing

### 3. Data Layer

#### PostgreSQL + pgvector
- **Role**: Primary database with vector capabilities
- **Port**: 5432
- **Features**:
  - ACID transactions
  - Vector similarity search
  - JSON/JSONB support
  - Full-text search
  - Horizontal scaling ready

**Schema Design:**
```sql
-- Core embeddings table
CREATE TABLE embeddings (
    id SERIAL PRIMARY KEY,
    content TEXT NOT NULL,
    embedding vector(1536),
    metadata JSONB,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Vector similarity index
CREATE INDEX embeddings_embedding_idx ON embeddings
USING hnsw (embedding vector_cosine_ops)
WITH (m = 16, ef_construction = 64);
```

#### Redis Cache
- **Role**: Caching, session management, pub/sub
- **Port**: 6379
- **Features**:
  - LLM response caching
  - Session storage
  - Rate limiting counters
  - Real-time messaging

**Cache Strategy:**
```mermaid
graph LR
    request[LLM Request] --> hash[Hash Input]
    hash --> check{Cache Hit?}
    check -->|Yes| return[Return Cached]
    check -->|No| llm[Call LLM]
    llm --> store[Store in Cache]
    store --> return
```

#### MinIO Object Storage
- **Role**: S3-compatible object storage
- **Ports**: 9000 (API), 9001 (Console)
- **Features**:
  - Document storage
  - Model file storage
  - Backup storage
  - Versioning support

### 4. Monitoring Layer

#### Grafana Dashboard
- **Role**: Observability and monitoring
- **Port**: 3001
- **Features**:
  - Real-time metrics
  - Custom dashboards
  - Alerting
  - Multi-datasource support

**Metrics Architecture:**
```mermaid
graph TB
    subgraph "Metrics Sources"
        postgres_metrics[PostgreSQL Metrics]
        redis_metrics[Redis Metrics]
        litellm_metrics[LiteLLM Metrics]
        nginx_metrics[Nginx Metrics]
        docker_metrics[Docker Metrics]
    end

    subgraph "Collection"
        grafana[Grafana]
    end

    subgraph "Dashboards"
        overview[System Overview]
        performance[Performance]
        usage[Usage Analytics]
        errors[Error Tracking]
    end

    postgres_metrics --> grafana
    redis_metrics --> grafana
    litellm_metrics --> grafana
    nginx_metrics --> grafana
    docker_metrics --> grafana

    grafana --> overview
    grafana --> performance
    grafana --> usage
    grafana --> errors
```

## 🔄 Data Flow Patterns

### 1. LLM Request Flow

```mermaid
sequenceDiagram
    participant C as Client
    participant N as Nginx
    participant L as LiteLLM
    participant R as Redis
    participant P as PostgreSQL
    participant LL as llama.cpp

    C->>N: HTTP Request
    N->>L: Forward Request
    L->>R: Check Cache
    alt Cache Hit
        R-->>L: Cached Response
        L-->>C: Return Response
    else Cache Miss
        L->>P: Log Request
        L->>LL: Forward to Model
        LL-->>L: Model Response
        L->>R: Cache Response
        L->>P: Log Response
        L-->>C: Return Response
    end
```

### 2. Document Processing Flow

```mermaid
sequenceDiagram
    participant U as User
    participant N as Nginx
    participant UN as Unstructured
    participant M as MinIO
    participant F as Flowise
    participant V as Vector DB

    U->>N: Upload Document
    N->>UN: Process Document
    UN->>M: Store Original
    UN-->>UN: Extract Text
    UN-->>N: Return Structured Data
    N-->>F: Send to Flowise
    F->>V: Generate Embeddings
    F->>V: Store Vectors
    F-->>U: Processing Complete
```

### 3. AI Agent Execution Flow

```mermaid
graph TB
    trigger[Trigger Event] --> flowise[Flowise Agent]
    flowise --> context[Load Context]
    context --> vectordb[Vector Search]
    vectordb --> llm[LLM Call via LiteLLM]
    llm --> response[Generate Response]
    response --> action[Execute Action]
    action --> store[Store Results]

    subgraph "Context Sources"
        vectordb
        postgres[PostgreSQL Data]
        external[External APIs]
    end

    subgraph "Actions"
        webhook[Webhook Call]
        email[Send Email]
        database[Database Update]
        file[File Operation]
    end
```

## 🏗️ Network Architecture

### Docker Network Configuration

```yaml
networks:
  ai-agents-network:
    driver: bridge
    ipam:
      driver: default
      config:
        - subnet: 172.20.0.0/16
```

### Service Communication

```mermaid
graph TB
    subgraph "Docker Network: 172.20.0.0/16"
        subgraph "Web Tier"
            nginx[nginx:80]
        end

        subgraph "Application Tier"
            litellm[litellm:4000]
            flowise[flowise:3000]
            unstructured[unstructured:8000]
            n8n[n8n:5678]
        end

        subgraph "Data Tier"
            postgres[postgres:5432]
            redis[redis:6379]
            minio[minio:9000/9001]
        end

        subgraph "Monitoring Tier"
            grafana[grafana:3000]
            promptfoo[promptfoo]
        end
    end

    nginx --> litellm
    nginx --> flowise
    nginx --> unstructured
    nginx --> n8n
    nginx --> grafana

    litellm --> postgres
    litellm --> redis
    flowise --> postgres
    n8n --> postgres
    grafana --> postgres
```

## 🔒 Security Architecture

### Authentication & Authorization

```mermaid
graph TB
    subgraph "Authentication Layers"
        nginx_auth[Nginx Basic Auth]
        api_keys[API Key Authentication]
        jwt[JWT Tokens]
        basic_auth[HTTP Basic Auth]
    end

    subgraph "Services"
        litellm[LiteLLM]
        n8n[n8n]
        grafana[Grafana]
        minio[MinIO]
    end

    api_keys --> litellm
    basic_auth --> n8n
    basic_auth --> grafana
    basic_auth --> minio
```

### Network Security

- **Internal Communication**: Services communicate via private Docker network
- **External Access**: Only through Nginx reverse proxy
- **Rate Limiting**: Implemented at Nginx level
- **SSL/TLS**: Configured for production deployment

### Data Security

- **Encryption at Rest**: Database and storage encryption
- **Encryption in Transit**: HTTPS/TLS for all communications
- **Access Control**: Role-based access for each service
- **Audit Logging**: Comprehensive logging of all operations

## 📈 Scalability Architecture

### Horizontal Scaling

```mermaid
graph TB
    subgraph "Load Balancer"
        nginx[Nginx]
    end

    subgraph "Application Instances"
        litellm1[LiteLLM Instance 1]
        litellm2[LiteLLM Instance 2]
        litellm3[LiteLLM Instance 3]
    end

    subgraph "Shared Data Layer"
        postgres_cluster[(PostgreSQL Cluster)]
        redis_cluster[(Redis Cluster)]
        minio_cluster[MinIO Cluster]
    end

    nginx --> litellm1
    nginx --> litellm2
    nginx --> litellm3

    litellm1 --> postgres_cluster
    litellm2 --> postgres_cluster
    litellm3 --> postgres_cluster

    litellm1 --> redis_cluster
    litellm2 --> redis_cluster
    litellm3 --> redis_cluster
```

### Vertical Scaling

- **Memory**: Increase container memory limits
- **CPU**: Allocate more CPU cores
- **Storage**: Expand volume sizes
- **GPU**: Add GPU support for model acceleration

## 🔄 State Management

### Stateful Services
- **PostgreSQL**: Persistent data storage
- **Redis**: Session and cache state
- **MinIO**: Object storage state

### Stateless Services
- **LiteLLM**: Request processing only
- **Flowise**: Configuration stored in database
- **Unstructured**: Processing only
- **Nginx**: Pure proxy functionality

## 📊 Performance Characteristics

### Throughput Expectations

| Component | Requests/Second | Latency (95th percentile) |
|-----------|----------------|---------------------------|
| Nginx | 10,000+ | <10ms |
| LiteLLM Gateway | 100-500 | 100-2000ms |
| PostgreSQL | 1000+ | <100ms |
| Redis | 10,000+ | <1ms |
| Vector Search | 100-1000 | 10-100ms |

### Resource Requirements

| Service | CPU | Memory | Storage |
|---------|-----|--------|---------|
| PostgreSQL | 2-4 cores | 4-8GB | 100GB+ |
| Redis | 1-2 cores | 2-4GB | 10GB |
| LiteLLM | 1-2 cores | 2-4GB | 1GB |
| Flowise | 1-2 cores | 2-4GB | 10GB |
| Nginx | 1 core | 512MB | 1GB |

## 🚀 Deployment Patterns

### Development Deployment
- Single machine deployment
- Docker Compose orchestration
- Local storage volumes
- Basic monitoring

### Production Deployment
- Multi-machine cluster
- Kubernetes orchestration
- Distributed storage
- Advanced monitoring
- High availability configuration

### Edge Deployment
- Lightweight configuration
- Reduced service set
- Local model storage
- Offline capabilities

## 🔧 Configuration Management

### Environment-Based Configuration
```bash
# Development
ENVIRONMENT=development
DEBUG=true
LOG_LEVEL=debug

# Production
ENVIRONMENT=production
DEBUG=false
LOG_LEVEL=info
```

### Service Discovery
- DNS-based service discovery within Docker network
- Health check endpoints for all services
- Automatic failover configuration

## 📝 Design Decisions

### Technology Choices

1. **PostgreSQL + pgvector**: Chosen for ACID compliance and vector capabilities
2. **Redis**: Selected for high-performance caching and pub/sub
3. **Docker**: Containerization for consistency and portability
4. **Nginx**: Proven reverse proxy with excellent performance
5. **LiteLLM**: Unified interface for multiple LLM providers

### Architecture Patterns

1. **Microservices**: Each component is independently deployable
2. **API Gateway**: Single entry point for all requests
3. **Event-Driven**: Asynchronous processing where appropriate
4. **CQRS**: Separation of read and write operations
5. **Circuit Breaker**: Fault tolerance for external dependencies

---

This architecture provides a solid foundation for building, testing, and deploying AI agents at scale while maintaining flexibility for future enhancements.