# TaskFlow – Enterprise DevOps Automation Platform

## Architecture Overview
Developer Commit -> GitHub -> GitHub Actions (Pytest, Gitleaks, Semgrep, pip-audit) -> Docker Build -> Trivy Scan & Syft SBOM -> GHCR -> Kubernetes Deployment -> Monitoring.
