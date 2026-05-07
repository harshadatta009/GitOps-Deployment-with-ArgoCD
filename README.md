# GitOps CI/CD Demo

A portfolio project demonstrating a complete GitOps pipeline using **GitHub Actions**, **Docker Hub**, **ArgoCD**, and **Kubernetes (Kind)**.

## Architecture

![GitOps CI/CD architecture diagram](diagram.png)

```
Developer push
      │
      ▼
┌─────────────────────────────────────────────────────┐
│              GitHub Actions CI/CD                   │
│  1. Build Docker image (tag = short Git SHA)        │
│  2. Push image to Docker Hub                        │
│  3. Update k8s/deployment.yaml with new image tag   │
│  4. Commit & push manifest back to main             │
└─────────────────────────────────────────────────────┘
      │  Git commit (manifest change)
      ▼
┌─────────────────────────────────────────────────────┐
│                    ArgoCD                           │
│  Detects drift between Git and cluster state        │
│  Automatically syncs the new Deployment             │
└─────────────────────────────────────────────────────┘
      │
      ▼
┌─────────────────────────────────────────────────────┐
│            Kind Kubernetes Cluster                  │
│  gitops-demo-app Deployment (2 replicas)            │
└─────────────────────────────────────────────────────┘
```

## Project Structure

```
.
├── app/
│   ├── main.py              # FastAPI application
│   └── requirements.txt
├── k8s/
│   ├── deployment.yaml      # Kubernetes Deployment (updated by CI)
│   └── service.yaml         # Kubernetes ClusterIP Service
├── argocd/
│   └── argocd-app.yaml      # ArgoCD Application manifest
├── .github/
│   └── workflows/
│       └── ci-cd.yaml       # GitHub Actions pipeline
├── Dockerfile               # Multi-stage, non-root image
├── .dockerignore
├── setup.sh                 # Local cluster bootstrap script
└── README.md
```

## Quick Start

### 1. Bootstrap the local cluster

```bash
chmod +x setup.sh
./setup.sh
```

This will:
- Create a Kind cluster named `gitops-demo`
- Install ArgoCD
- Print the admin password and port-forward command

### 2. Configure ArgoCD

Edit `argocd/argocd-app.yaml` and replace the `repoURL` placeholder with your GitHub repository URL, then apply it:

```bash
kubectl apply -f argocd/argocd-app.yaml
```

### 3. Add GitHub Secrets

In your GitHub repository go to **Settings → Secrets and variables → Actions** and add:

| Secret | Description |
|---|---|
| `DOCKERHUB_USERNAME` | Your Docker Hub username |
| `DOCKERHUB_TOKEN` | A Docker Hub access token (not your password) |
| `GH_PAT` | A GitHub Personal Access Token with `repo` scope |

### 4. Trigger the pipeline

Push any change to `app/` or `Dockerfile` on the `main` branch. The pipeline will:
1. Build and push a new Docker image tagged with the short Git SHA
2. Update `k8s/deployment.yaml` with the new tag
3. Commit the change back — ArgoCD picks it up and rolls out the update

### 5. Access the ArgoCD UI

```bash
kubectl port-forward svc/argocd-server -n argocd 8080:443
```

Open **https://localhost:8080** — username `admin`, password from `setup.sh` output.

## Local Development

```bash
cd app
pip install -r requirements.txt
uvicorn main:app --reload
# → http://localhost:8000
```
