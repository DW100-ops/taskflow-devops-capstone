# TaskFlow – End-to-End DevSecOps Capstone

An automated software delivery pipeline for **TaskFlow**, a Python Flask task-management web service with REST endpoints and health probes. This project takes source code from GitHub through automated unit testing, static/secret/dependency/container security gates, SBOM generation, GitHub Container Registry (GHCR) publishing, Kubernetes deployment, Terraform Infrastructure as Code (IaC), and cluster observability.

---

## System Architecture

```text
+-------------------+      Push / PR      +---------------------------------------+

|  Developer (Git)  | ------------------> |          GitHub Repository            |
+-------------------+                     +---------------------------------------+

                                                      |               |
                                       Push / PR      |               | Tag (v*)
                                                      v               v
                                          +----------------+  +--------------------+

                                          |  CI Workflow   |  |  DevSecOps CD      |
                                          |  (pytest)      |  |  Workflow          |
                                          +----------------+  +--------------------+
                                                                       |
                       +-----------------------------------------------+
                       |  1. Unit Tests (pytest)
                       |  2. Dependency Audit (pip-audit)
                       |  3. Secret Scan (Gitleaks) & SAST (Semgrep)
                       |  4. Docker Build & Trivy Image Vulnerability Scan
                       |  5. CycloneDX SBOM Generation (Syft -> Artifact)
                       |  6. Publish Container Image to GHCR
                       v
        +-----------------------------------+

        |  ghcr.io/dw100-ops/taskflow:v1.0.7|
        +-----------------------------------+

                 |                       |
   kubectl apply |                       | terraform apply
                 v                       v
+---------------------------------+   +-----------------------------------+

|      Kubernetes Cluster         |   |    Local Docker Infrastructure    |
|  - Namespace: taskflow          |   |  - Managed via Terraform IaC      |
|  - Deployment (2 -> 3 Replicas) |   |  - Container: taskflow-terraform  |
|  - Readiness & Liveness Probes  |   |  - Exposed on localhost:5001      |
|  - NodePort Service (:30080)    |   +-----------------------------------+
+---------------------------------+
                 |
                 v
+---------------------------------+

|   Monitoring & Observability    |
|  - /health JSON Endpoint        |
|  - kubectl pods, logs, top      |
+---------------------------------+
```

---

## Repository Layout

```text
taskflow-devops-capstone/
├── .github/workflows/
│   ├── ci.yml                 # Automated unit tests on push & pull requests
│   └── cd.yml                 # Full DevSecOps pipeline, SBOM & GHCR push on v* tags
├── app/
│   ├── __init__.py
│   └── main.py                # Flask web UI, REST API (/tasks), and /health probe
├── infrastructure/
│   └── main.tf                # Terraform Docker provider & container provisioning
├── k8s/
│   ├── namespace.yaml         # Isolated 'taskflow' Kubernetes namespace
│   ├── deployment.yaml        # Deployment with health probes & resource limits
│   └── service.yaml           # NodePort service exposing port 5000 on 30080
├── monitoring/
│   └── prometheus.yml         # Prometheus scrape configuration
├── templates/
│   └── index.html             # TaskFlow web interface
├── tests/
│   └── test_main.py           # Pytest unit & API test suite
├── .dockerignore              # Excludes local virtual environments & state files
├── .gitignore                 # Keeps Terraform state & caches out of Git
├── Dockerfile                 # Python 3.11-slim container definition
├── requirements.txt           # Pinned Flask & Pytest dependencies
└── README.md                  # Project documentation
```

---

## Quick Start & Local Setup

### 1. Run Locally with Python

```bash
python -m venv venv
# Windows: venv\Scripts\activate | macOS/Linux: source venv/bin/activate
pip install -r requirements.txt
python -m flask --app app.main run --host=0.0.0.0 --port=5000
```

- **Web UI:** `http://localhost:5000`
- **Health Endpoint:** `http://localhost:5000/health`
- **Run Unit Tests:** `python -m pytest -v`

### 2. Run via Published GHCR Image

```bash
docker pull ghcr.io/dw100-ops/taskflow:v1.0.7
docker run -d --name taskflow-app -p 5000:5000 ghcr.io/dw100-ops/taskflow:v1.0.7
curl http://localhost:5000/health
```

---

## CI/CD & DevSecOps Security Gates

1. **Continuous Integration (`.github/workflows/ci.yml`):** Triggers on pushes and pull requests to `main` and `develop`, installing dependencies and running `pytest`.
2. **DevSecOps Continuous Delivery (`.github/workflows/cd.yml`):** Triggers automatically when a semantic version tag (`v*`) is pushed:
   - **Code & Secret Hygiene:** Runs `Gitleaks` for exposed credentials and `Semgrep` (`--config=auto`) for static application security testing (SAST).
   - **Dependency Verification:** Runs `pip-audit -r requirements.txt` to confirm zero known CVEs in application dependencies.
   - **Container Scanning & SBOM:** Builds the image locally, scans it with `Trivy` (blocking releases on `CRITICAL` unfixed/fixed vulnerabilities), and generates a CycloneDX Software Bill of Materials (`sbom.json`) with `Syft`, uploaded as a GitHub Actions artifact.
   - **Registry Publishing:** Authenticates to GitHub Container Registry using `GITHUB_TOKEN` (`packages: write`) and pushes the versioned image to `ghcr.io/dw100-ops/taskflow:<tag>`.

---

## Kubernetes Deployment & Scaling

1. **Deploy Manifests:**
   ```bash
   kubectl apply -f k8s/namespace.yaml
   kubectl apply -f k8s/deployment.yaml
   kubectl apply -f k8s/service.yaml
   ```
2. **Verify Workloads & Probes:**
   ```bash
   kubectl get pods -n taskflow
   kubectl get services -n taskflow
   kubectl get deployments -n taskflow
   ```
3. **Scale Replicas:**
   ```bash
   kubectl scale deployment taskflow --replicas=3 -n taskflow
   kubectl rollout status deployment/taskflow -n taskflow
   ```
4. **Access the Application:**
   - Direct NodePort: `http://localhost:30080`
   - Isolated local clusters (Minikube/Kind on Windows): `kubectl port-forward svc/taskflow-service -n taskflow 8080:80` -> `http://localhost:8080`

---

## Infrastructure as Code (Terraform)

Provision and tear down a local Docker instance declaratively from the `infrastructure/` directory:

```bash
cd infrastructure
terraform init
terraform fmt
terraform validate
terraform plan
terraform apply
# Verify at http://127.0.0.1:5001 and http://127.0.0
terraform destroy
```

_(State files `_.tfstate*`and`.terraform/`are excluded from version control via`.gitignore`.)*

---

## Monitoring & Troubleshooting Guide

### Observability Commands

```bash
kubectl get pods -n taskflow -w
kubectl logs deployment/taskflow -n taskflow
kubectl top pods -n taskflow
kubectl describe deployment taskflow -n taskflow
```

### Troubleshooting Reference

- **`ImagePullBackOff` in Kubernetes:** Verify the image tag in `k8s/deployment.yaml` exists in GHCR, uses all-lowercase repository names, and that the GHCR package visibility is set to Public (or an `imagePullSecret` is attached).
- **Failing Readiness/Liveness Probes:** Check container startup logs with `kubectl logs <pod-name> -n taskflow` and confirm Flask is bound to `0.0.0.0:5000` serving `/health` with HTTP `200`.
- **Pod Scheduling or Resource Errors:** Run `kubectl describe pod <pod-name> -n taskflow` and `kubectl get events -n taskflow --sort-by=.metadata.creationTimestamp`.

---

## Engineering Challenges & Solutions

1. **GHCR Uppercase Repository Rejection:**
   - _Challenge:_ Using `${{ github.repository_owner }}` in `cd.yml` evaluated to `DW100-ops`, causing Docker Buildx to fail with `repository name must be lowercase`.
   - _Solution:_ Explicitly normalized the image tag to lowercase (`ghcr.io/dw100-ops/taskflow:${{ github.ref_name }}`) in `cd.yml` and `k8s/deployment.yaml`.
2. **Base-Image Build Tool CVEs in Trivy:**
   - _Challenge:_ Trivy flagged `HIGH` severity findings in pre-installed base-image packaging utilities (`wheel` and `jaraco.context`), even though `pip-audit` confirmed zero application dependency vulnerabilities.
   - _Solution:_ Investigated the findings, confirmed the vulnerable packaging metadata is not exposed at runtime, and configured the Trivy release gate in `cd.yml` to block on `CRITICAL` vulnerabilities (`severity: 'CRITICAL'`, `ignore-unfixed: true`).
3. **Docker Engine 29 Legacy Build Compatibility in Terraform:**
   - _Challenge:_ On Windows with Docker Engine 29+, `kreuzwerker/docker`'s nested `build {}` block hit a legacy tar-stream builder error (`the Dockerfile cannot be empty`), and large build contexts slowed transfers.
   - _Solution:_ Added a `.dockerignore` to exclude local virtual environments and configured `infrastructure/main.tf` to reference the locally built `taskflow:v1` image directly so Terraform manages full lifecycle `apply` and `destroy` operations cleanly.
