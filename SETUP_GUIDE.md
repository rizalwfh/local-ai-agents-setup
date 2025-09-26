# 📋 AI Agents Platform - Complete Setup Guide

This guide provides step-by-step instructions for setting up the AI Agents Platform from scratch.

## 📋 Table of Contents

1. [Prerequisites](#prerequisites)
2. [Initial Setup](#initial-setup)
3. [Service Configuration](#service-configuration)
4. [First-Time Setup](#first-time-setup)
5. [Verification](#verification)
6. [Common Issues](#common-issues)

## 🔧 Prerequisites

### System Requirements

- **Operating System**: Linux, macOS, or Windows with WSL2
- **Memory**: Minimum 8GB RAM (16GB recommended)
- **Storage**: 20GB free disk space
- **CPU**: Multi-core processor (4+ cores recommended)

### Required Software

#### 1. Install Docker

**Linux (Ubuntu/Debian):**
```bash
# Update package index
sudo apt update

# Install Docker
curl -fsSL https://get.docker.com -o get-docker.sh
sudo sh get-docker.sh

# Add user to docker group
sudo usermod -aG docker $USER
newgrp docker

# Verify installation
docker --version
```

**macOS:**
```bash
# Using Homebrew
brew install --cask docker

# Or download Docker Desktop from docker.com
```

**Windows:**
- Install Docker Desktop from docker.com
- Enable WSL2 integration

#### 2. Install Docker Compose

Docker Compose v2 is included with Docker Desktop. For Linux:

```bash
# Docker Compose is now included with Docker
docker compose version

# If not available, install manually
sudo curl -L "https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
sudo chmod +x /usr/local/bin/docker-compose
```

#### 3. Install Git (if not already installed)

```bash
# Linux
sudo apt install git

# macOS
brew install git

# Windows
# Download from git-scm.com
```

## 🏗️ Initial Setup

### 1. Clone the Repository

```bash
# Clone the repository
git clone <repository-url>
cd local-ai-agents-setup

# Verify the structure
ls -la
```

Expected directory structure:
```
local-ai-agents-setup/
├── docker-compose.yml
├── .env.example
├── configs/
├── scripts/
├── README.md
└── SETUP_GUIDE.md
```

### 2. Environment Configuration

```bash
# Copy environment template
cp .env.example .env

# Edit the configuration
nano .env  # or use your preferred editor
```

**Important Environment Variables to Configure:**

```bash
# Update these with your local llama.cpp servers
LLAMA_CPP_SERVER_1=http://host.docker.internal:8080/v1
LLAMA_CPP_SERVER_2=http://host.docker.internal:8081/v1
LLAMA_CPP_SERVER_3=http://host.docker.internal:8082/v1

# Change default passwords for security
POSTGRES_PASSWORD=your-secure-database-password
REDIS_PASSWORD=your-secure-redis-password
LITELLM_MASTER_KEY=your-secure-api-key

# Update service credentials
N8N_BASIC_AUTH_PASSWORD=your-n8n-password
GRAFANA_ADMIN_PASSWORD=your-grafana-password
MINIO_ROOT_PASSWORD=your-minio-password
```

### 3. Prepare Local LLM Servers

Before starting the platform, you need llama.cpp servers running locally.

#### Download llama.cpp

```bash
# Clone llama.cpp repository
git clone https://github.com/ggerganov/llama.cpp.git
cd llama.cpp

# Build llama.cpp
make server

# Or build with CUDA support (if you have NVIDIA GPU)
make server LLAMA_CUDA=1
```

#### Download Models

```bash
# Create models directory
mkdir -p models/

# Download example models (choose based on your hardware)
# Example: Llama 3.2 3B Instruct (smaller model)
wget https://huggingface.co/microsoft/Phi-3-mini-4k-instruct-gguf/resolve/main/Phi-3-mini-4k-instruct-q4.gguf -O models/phi-3-mini.gguf

# For larger models, use huggingface-hub
pip install huggingface-hub
huggingface-cli download microsoft/Phi-3-mini-4k-instruct-gguf Phi-3-mini-4k-instruct-q4.gguf --local-dir models/
```

#### Start LLM Servers

```bash
# Terminal 1: Start first model server
./llama-cpp-server -m models/phi-3-mini.gguf -c 4096 --host 0.0.0.0 --port 8080

# Terminal 2: Start second model server (if you have multiple models)
./llama-cpp-server -m models/another-model.gguf -c 4096 --host 0.0.0.0 --port 8081

# Terminal 3: Start third model server (optional)
./llama-cpp-server -m models/code-model.gguf -c 4096 --host 0.0.0.0 --port 8082
```

**Test LLM Server Connectivity:**
```bash
# Test if server is running
curl http://localhost:8080/v1/models

# Test completion
curl -X POST http://localhost:8080/v1/chat/completions \
  -H "Content-Type: application/json" \
  -d '{
    "messages": [{"role": "user", "content": "Hello!"}],
    "temperature": 0.7
  }'
```

## ⚙️ Service Configuration

### 1. Configure LiteLLM Models

Edit `configs/litellm/config.yaml` to match your models:

```yaml
model_list:
  - model_name: "phi-3-mini"
    litellm_params:
      model: "openai/phi-3-mini"
      api_base: "http://host.docker.internal:8080/v1"
      api_key: "not-needed"
      rpm: 60
      tpm: 8000
    model_info:
      description: "Phi-3 Mini 4K Instruct model"
      max_tokens: 4096
```

### 2. Verify Docker Network Access

Test if Docker can access your host machine:

```bash
# Start a test container
docker run --rm alpine/curl:latest curl -v http://host.docker.internal:8080/v1/models

# If the above fails, you may need to use your actual IP address
ip addr show | grep inet
# Replace host.docker.internal with your actual IP in .env
```

## 🚀 First-Time Setup

### 1. Create Data Directories

```bash
# Make scripts executable
chmod +x scripts/*.sh

# Create necessary directories
mkdir -p data/{postgres,redis,minio,grafana} logs backups
```

### 2. Start the Platform

```bash
# Full startup with image pulling and health checks
./scripts/start.sh

# Monitor the startup process
docker-compose logs -f
```

**Expected Output:**
```
🚀 AI Agents Platform Startup Script
====================================

[SUCCESS] Docker is running
[SUCCESS] Docker Compose is available: docker compose
[SUCCESS] .env file exists
[INFO] Creating necessary directories...
[SUCCESS] Directories created
[INFO] Pulling latest Docker images...
...
[SUCCESS] All services started successfully!

🌐 Access URLs:
  ┌─ Main Dashboard: http://localhost:80
  ├─ LiteLLM Gateway: http://localhost:4000
  ├─ Flowise (AI Agents): http://localhost:3000
  ...
```

### 3. Initial Service Configuration

#### PostgreSQL Setup

```bash
# Connect to PostgreSQL to verify setup
docker exec -it ai-agents-postgres psql -U ai_user -d ai_agents

# Check pgvector extension
SELECT * FROM pg_extension WHERE extname = 'vector';

# Test sample data
SELECT content, metadata FROM embeddings LIMIT 3;

\q
```

#### LiteLLM Gateway Test

```bash
# Test LiteLLM health
curl http://localhost:4000/health

# List available models
curl -H "Authorization: Bearer sk-litellm-master-key-2024" \
  http://localhost:4000/v1/models

# Test completion
curl -X POST http://localhost:4000/v1/chat/completions \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer sk-litellm-master-key-2024" \
  -d '{
    "model": "phi-3-mini",
    "messages": [{"role": "user", "content": "What is AI?"}],
    "max_tokens": 100
  }'
```

## ✅ Verification

### 1. Service Health Check

```bash
# Check all services
./scripts/start.sh health

# Check specific service logs
docker-compose logs litellm
docker-compose logs flowise
```

### 2. Access Each Service

| Service | URL | Test |
|---------|-----|------|
| LiteLLM | http://localhost:4000 | `curl http://localhost:4000/health` |
| Flowise | http://localhost:3000 | Open in browser, should show interface |
| n8n | http://localhost:5678 | Login with admin/admin123 |
| Grafana | http://localhost:3001 | Login with admin/admin123 |
| MinIO | http://localhost:9001 | Login with minioadmin/minioadmin123 |
| Unstructured | http://localhost:8000 | `curl http://localhost:8000/healthcheck` |

### 3. Functional Tests

#### Test Document Processing

```bash
# Create a test document
echo "This is a test document for the AI Agents Platform." > test.txt

# Process with Unstructured API
curl -X POST http://localhost:8000/general/v0/general \
  -F "files=@test.txt" \
  -H "accept: application/json"
```

#### Test Flowise Integration

1. Open http://localhost:3000
2. Create a new Chatflow
3. Add a Chat Model node:
   - Model: Custom
   - Base URL: `http://litellm:4000/v1`
   - API Key: `sk-litellm-master-key-2024`
   - Model Name: `phi-3-mini`
4. Test the chatflow

#### Run LLM Evaluations

```bash
# Enter Promptfoo container
docker exec -it ai-agents-promptfoo sh

# Run evaluations
npm run eval

# View results
npm run view
```

## 🐛 Common Issues

### Issue 1: Docker Permission Denied

**Symptoms**: "permission denied while trying to connect to the Docker daemon"

**Solution**:
```bash
# Add user to docker group
sudo usermod -aG docker $USER
newgrp docker

# Restart Docker service
sudo systemctl restart docker
```

### Issue 2: Port Already in Use

**Symptoms**: "Port 8080 is already in use"

**Solution**:
```bash
# Find process using the port
lsof -i :8080

# Kill the process or change port in .env
# Update LLAMA_CPP_SERVER_1 to use different port
```

### Issue 3: LiteLLM Can't Connect to llama.cpp

**Symptoms**: Connection refused errors in LiteLLM logs

**Solution**:
```bash
# Test host.docker.internal resolution
docker run --rm alpine/curl:latest nslookup host.docker.internal

# If fails, use your actual IP address
ip addr show | grep "inet 192"

# Update .env with actual IP
LLAMA_CPP_SERVER_1=http://192.168.1.100:8080/v1
```

### Issue 4: Database Connection Issues

**Symptoms**: "database connection failed"

**Solution**:
```bash
# Check PostgreSQL container
docker logs ai-agents-postgres

# Restart PostgreSQL
docker-compose restart postgres

# Wait for initialization
sleep 30

# Test connection
docker exec ai-agents-postgres pg_isready -U ai_user
```

### Issue 5: Out of Memory

**Symptoms**: Containers getting killed, OOMKilled status

**Solution**:
```bash
# Check memory usage
docker stats

# Adjust memory limits in docker-compose.yml
# Or close other applications to free memory
# Consider upgrading system RAM
```

### Issue 6: SSL/TLS Errors

**Symptoms**: Certificate verification errors

**Solution**:
```bash
# For development, disable SSL verification
export PYTHONHTTPSVERIFY=0
export NODE_TLS_REJECT_UNAUTHORIZED=0

# Or add proper certificates for production
```

## 🔧 Advanced Configuration

### Enable GPU Support

For NVIDIA GPUs:

```bash
# Install nvidia-docker2
curl -s -L https://nvidia.github.io/nvidia-docker/gpgkey | sudo apt-key add -
distribution=$(. /etc/os-release;echo $ID$VERSION_ID)
curl -s -L https://nvidia.github.io/nvidia-docker/$distribution/nvidia-docker.list | sudo tee /etc/apt/sources.list.d/nvidia-docker.list
sudo apt-get update
sudo apt-get install -y nvidia-docker2
sudo systemctl restart docker

# Add GPU support to docker-compose.yml
```

### Performance Tuning

```bash
# Increase file descriptor limits
echo "* soft nofile 65536" | sudo tee -a /etc/security/limits.conf
echo "* hard nofile 65536" | sudo tee -a /etc/security/limits.conf

# Optimize Docker settings
sudo nano /etc/docker/daemon.json
```

```json
{
  "log-driver": "json-file",
  "log-opts": {
    "max-size": "10m",
    "max-file": "3"
  },
  "default-ulimits": {
    "nofile": {
      "hard": 65536,
      "soft": 65536
    }
  }
}
```

## 📞 Getting Help

If you encounter issues not covered here:

1. Check service logs: `docker-compose logs [service-name]`
2. Verify environment configuration: `cat .env`
3. Test individual components
4. Check the main README.md for additional information
5. Open an issue in the project repository

## 🎉 Next Steps

Once everything is working:

1. **Configure Models**: Add your specific models to LiteLLM
2. **Build Agents**: Create your first AI agent in Flowise
3. **Set Up Monitoring**: Configure Grafana dashboards
4. **Create Workflows**: Build automation in n8n
5. **Test & Evaluate**: Use Promptfoo for testing
6. **Scale & Deploy**: Move to production configuration

---

**🚀 You're ready to start building AI agents!**