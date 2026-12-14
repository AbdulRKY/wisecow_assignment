# Wisecow — Kubernetes Deployment with CI/CD and TLS

## Project Overview

This project demonstrates the containerization and deployment of the Wisecow application on a local Kubernetes cluster, with automated image builds, GitOps-based continuous deployment, and HTTPS using an Nginx sidecar.

The original application generates random fortunes displayed using `cowsay`. Its application logic and original port (4499) are retained.

- Original project: https://github.com/nyrahul/wisecow
- Assignment repository: https://github.com/AbdulRKY/wisecow_assignment
- Container registry: https://hub.docker.com/r/abdulrky/wisecow
- Local application URL: https://localhost:4499

## Objectives

- Containerize the application using Docker.
- Deploy and expose the application using Kubernetes.
- Automate Docker image builds and pushes using GitHub Actions.
- Implement continuous deployment using Argo CD.
- Enable TLS communication without modifying the original application logic.

## Technology Stack

| Tool | Purpose |
| --- | --- |
| Bash | Original Wisecow application |
| Docker | Application containerization |
| Docker Hub | Container image registry |
| Kubernetes | Container orchestration |
| GitHub Actions | Continuous integration and image publication |
| Argo CD | GitOps-based continuous deployment |
| Nginx | TLS termination using a sidecar container |
| OpenSSL | Self-signed TLS certificate generation |
| Kubernetes Secret | TLS certificate and private key storage |
| Docker Desktop / WSL Ubuntu | Local development and deployment environment |

## Architecture

### CI/CD architecture

```mermaid
flowchart TD
    A[Developer] -->|Push to main| B[GitHub Repository]
    B -->|Trigger workflow| C[GitHub Actions]
    C -->|Build and push SHA-tagged image| D[Docker Hub]
    C -->|Commit updated image tag| B
    B -->|Watch desired manifests| E[Argo CD]
    E -->|Synchronize| F[Kubernetes Cluster]
    D -->|Pull image| F
```

### Application and TLS architecture

```mermaid
flowchart TD
    U[Browser] -->|HTTPS localhost:4499| S[LoadBalancer Service:4499]
    S -->|TLS traffic to port 8443| N
    subgraph P[Kubernetes Pod]
        N[Nginx sidecar:8443] -->|Plain HTTP over loopback| W[Wisecow:4499]
    end
    T[Kubernetes TLS Secret] -->|Mount certificate and key| N
    C[Nginx ConfigMap] -->|Mount configuration| N
```

TLS terminates at Nginx. Communication between Nginx and Wisecow uses HTTP over the shared Pod loopback interface. This is not end-to-end TLS.

## Repository Structure

```text
wisecow_assignment/
├── .github/
│   └── workflows/
│       └── ci.yaml
├── Dockerfile
├── deployment.yaml
├── service.yaml
├── nginx-config.yaml
├── wisecow.sh
└── README.md
```

The structure lists the principal project files. TLS private keys are intentionally excluded from the repository.

## Prerequisites

- Git and a Bash-compatible terminal (WSL Ubuntu is suitable).
- Docker Desktop with Kubernetes and WSL integration enabled.
- Docker CLI, kubectl and OpenSSL.
- A Docker Hub account and a GitHub repository for running your own CI pipeline.
- Argo CD for automated deployment.

Verify the environment:

```bash
docker version
kubectl get nodes
openssl version
```

## 1. Clone the Repository

```bash
git clone https://github.com/AbdulRKY/wisecow_assignment.git
cd wisecow_assignment
```

On WSL, clone into the Linux filesystem rather than a Windows-mounted directory such as `/mnt/c`, because the application uses a named pipe (FIFO).

## 2. Run the Original Application (Optional)

```bash run original application commands
sudo apt-get update
sudo apt-get install -y fortune-mod cowsay netcat-openbsd
export PATH="/usr/games:$PATH"
chmod +x wisecow.sh
./wisecow.sh
```

Expected startup message:

```text
Wisdom served on port=4499...
```

The original application serves HTTP on port 4499. Stop it with `Ctrl+C` before running another local deployment on the same port. This step is optional; Kubernetes starts the script automatically through the Docker image.

## 3. Dockerization

The Dockerfile uses Ubuntu 24.04, installs the application dependencies, copies the source, configures the executable and PATH, exposes port 4499, and starts `wisecow.sh`.

Build and test the image independently:

```bash
docker build -t wisecow:1.0 .
docker run -d --name wisecow-container -p 4499:4499 wisecow:1.0
docker ps
docker logs wisecow-container
```

Access `http://localhost:4499` for this standalone HTTP test. Stop and remove the test container before using the Kubernetes LoadBalancer on the same port:

```bash
docker rm -f wisecow-container
```

## 4. Configure TLS

Generate a self-signed certificate outside the repository:

```bash
mkdir -p "$HOME/wisecow-tls"
chmod 700 "$HOME/wisecow-tls"
openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout "$HOME/wisecow-tls/tls.key" \
  -out "$HOME/wisecow-tls/tls.crt" \
  -subj "/CN=localhost" \
  -addext "subjectAltName=DNS:localhost,IP:127.0.0.1"
chmod 600 "$HOME/wisecow-tls/tls.key"
```

Create the Kubernetes TLS Secret before deploying the application:

```bash
kubectl create secret tls wisecow-tls \
  --cert="$HOME/wisecow-tls/tls.crt" \
  --key="$HOME/wisecow-tls/tls.key" \
  -n default
kubectl get secret wisecow-tls -n default
```

If the Secret already exists, reuse it or deliberately update it rather than generating an unrelated certificate. Never commit the private key to GitHub.

## 5. Kubernetes Deployment

| Manifest | Purpose |
| --- | --- |
| `deployment.yaml` | Runs one Pod containing Wisecow and the Nginx sidecar |
| `service.yaml` | Exposes port 4499 and forwards traffic to Nginx port 8443 |
| `nginx-config.yaml` | Configures Nginx stream TLS termination and forwarding to Wisecow |

The deployment mounts the Nginx configuration and TLS Secret as read-only volumes. The original application continues listening on port 4499.

Validate manifests:

```bash
kubectl apply --dry-run=client -f nginx-config.yaml -f deployment.yaml -f service.yaml
```

For a standalone Kubernetes test without Argo CD, apply the manifests:

```bash kubernetes deploy application
kubectl apply -f nginx-config.yaml -f deployment.yaml -f service.yaml
```

For the GitOps deployment described below, let Argo CD apply and manage these resources instead of manually applying changes.

## 6. Continuous Integration — GitHub Actions

The workflow is stored in `.github/workflows/ci.yaml` and runs on pushes to the `main` branch.

### Repository secrets

In GitHub, navigate to **Settings → Secrets and variables → Actions** and configure:

| Secret | Value |
| --- | --- |
| `DOCKERHUB_USERNAME` | Docker Hub username |
| `DOCKERHUB_TOKEN` | Docker Hub access token with read/write permissions |

For a fork or a different registry account, update the image repository references in the workflow and deployment manifest accordingly.

The workflow requires `contents: write` permission to commit the updated deployment manifest. Repository policies must allow this operation.

### Workflow stages

1. Check out the source code.
2. Authenticate to Docker Hub using GitHub Actions secrets.
3. Build a Docker image tagged with the triggering Git commit SHA.
4. Push the image to Docker Hub.
5. Update the Wisecow image tag in `deployment.yaml`.
6. Commit and push the updated manifest to GitHub.

SHA-based image tags provide traceability between source commits and container images. The workflow uses the GitHub Actions token for the manifest commit; such pushes normally do not trigger another push-based workflow run.

## 7. Continuous Deployment — Argo CD

Install Argo CD in the local cluster:

```bash
kubectl create namespace argocd
kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
kubectl get pods -n argocd
```

Wait until the Argo CD components are ready. The stable installation URL is a moving reference; pin a tested release for reproducible production installations.

Access the dashboard:

```bash
kubectl port-forward svc/argocd-server -n argocd 8080:443
```

Open `https://localhost:8080`. In a separate terminal, retrieve the initial administrator password if required:

```bash
kubectl -n argocd get secret argocd-initial-admin-secret \
  -o jsonpath='{.data.password}' | base64 -d; echo
```

Log in with username `admin`. Do not share the password or include it in screenshots.

Create an Argo CD Application using these settings:

| Setting | Value |
| --- | --- |
| Application name | wisecow |
| Project | default |
| Repository URL | https://github.com/AbdulRKY/wisecow_assignment.git |
| Target revision | main (or HEAD when the default branch is main) |
| Path | . |
| Cluster | https://kubernetes.default.svc |
| Namespace | default |
| Automatic sync | Enabled |
| Self-heal | Enabled |
| Automatic pruning | Disabled |

Argo CD monitors the repository and synchronizes the desired manifests when the image tag or other configuration changes. Kubernetes then performs the deployment rollout and pulls the required image from Docker Hub.

## 8. Access and Verify the Application

```bash Verify application
kubectl get applications -n argocd
kubectl get pods -l app=wisecow
kubectl rollout status deployment/wisecow-deployment
kubectl get svc wisecow-service
kubectl get deployment wisecow-deployment \
  -o jsonpath='{.spec.template.spec.containers[*].name}'; echo
```

Expected results: Argo CD reports `Synced` and `Healthy`, the Pod reports `2/2 Running`, and the deployment contains `wisecow nginx`.

Open **https://localhost:4499** in the Windows browser. The local Docker Desktop LoadBalancer must be running and reachable.

The browser may show a certificate warning because the certificate is self-signed. This is expected for this local demonstration; it does not establish trusted server identity.

Test connectivity from Windows PowerShell:

```powershell
curl.exe -k -v --max-time 10 https://localhost:4499
```

Expected: a successful TLS connection, HTTP 200 and the Wisecow response. The `-k` flag bypasses certificate verification and is for local diagnostics only.

To verify trust explicitly from a terminal that can reach the service and access the generated certificate:

```bash
curl --cacert "$HOME/wisecow-tls/tls.crt" --max-time 10 https://localhost:4499
```

## 9. Verify the CI/CD Pipeline

With a clean working tree and your own configured repository, trigger a test build:

```bash
git pull --rebase origin main
git commit --allow-empty -m "Verify automated deployment"
git push origin main
```

Check the GitHub Actions run, Docker Hub image tag, Argo CD revision and Kubernetes rollout. Confirm that the new deployment uses the image built for the triggering commit.

```bash
kubectl get deployment wisecow-deployment \
  -o jsonpath='{.spec.template.spec.containers[?(@.name=="wisecow")].image}'; echo
kubectl rollout status deployment/wisecow-deployment
```

## 10. Troubleshooting

| Issue | Diagnostic or resolution |
| --- | --- |
| FIFO creation fails on WSL | Move the repository to the Linux filesystem. |
| Docker Hub push denied | Check the username, access token and read/write permissions. |
| Git push rejected | Fetch remote changes, resolve conflicts and rebase safely; do not force push. |
| Argo CD synced to an older revision | Compare remote commit and manifests, then request a hard refresh if necessary. |
| ImagePullBackOff | Inspect Pod events and verify the image tag, registry connectivity and credentials. |
| Nginx container fails | Check Nginx logs, ConfigMap and TLS Secret mounts. |
| Browser certificate warning | Expected for an untrusted self-signed certificate; use explicit certificate trust for verification. |

Useful commands:

```bash
kubectl describe pod -l app=wisecow
kubectl logs deployment/wisecow-deployment -c wisecow
kubectl logs deployment/wisecow-deployment -c nginx
kubectl describe application wisecow -n argocd
kubectl annotate application wisecow -n argocd argocd.argoproj.io/refresh=hard --overwrite
```

### Local Docker Desktop registry issue encountered

During testing, the Kubernetes node's registry mirror returned short-read/EOF errors while pulling newly published images. Direct Docker Hub pulls succeeded. A Docker Hub-specific containerd registry configuration resolved the issue in the local `desktop-control-plane` node.

The environment-specific workaround used was:

```bash
docker exec desktop-control-plane mkdir -p /etc/containerd/certs.d/docker.io
docker exec desktop-control-plane sh -c 'printf "server = \"https://registry-1.docker.io\"\n" > /etc/containerd/certs.d/docker.io/hosts.toml'
```

This is not a general installation requirement. Inspect and back up existing registry configuration before changing it, and use the workaround only if the same issue is diagnosed. Docker Desktop updates or cluster recreation may remove this configuration.

## 11. Results and Assignment Status

| Requirement | Result |
| --- | --- |
| Dockerization | Implemented and tested |
| Kubernetes Deployment and Service | Implemented and tested |
| Automated image build and push | Successful GitHub Actions runs reported |
| Continuous Deployment (challenge goal) | Automated rollout demonstrated with Argo CD |
| TLS implementation (challenge goal) | Nginx sidecar deployed; HTTPS page loaded in browser |
| Final certificate verification | Run the curl checks above before submission |

The TLS-enabled Pod was observed with `2/2 Running` and zero restarts. Argo CD reported `Synced` and `Healthy` after a hard refresh. The browser displayed the Wisecow application over HTTPS with the expected self-signed certificate warning.

## 12. Security and Production Considerations

- Never commit private keys, Docker Hub tokens or Argo CD credentials.
- Restrict access to Kubernetes Secrets using RBAC; base64 encoding alone is not encryption.
- Use a trusted certificate and automated renewal for production deployments.
- The current design encrypts traffic up to Nginx, not the internal application connection.
- The local cluster and single replica are intended for demonstration, not high availability.
- Add appropriate readiness probes, resource requests and limits, image scanning and deployment monitoring for production.
- Improve pipeline concurrency and stale-build protection before supporting simultaneous production releases.
- The latest TLS rollout required an Argo CD hard refresh; automatic detection should be retested with a fresh commit.

## 13. Screenshots and Submission Evidence

Recommended evidence to add before submission:

- Successful GitHub Actions workflow.
- SHA-tagged Docker Hub image.
- Argo CD application showing Synced and Healthy.
- Kubernetes Pod showing 2/2 Running.
- Wisecow application loaded over HTTPS.
- TLS verification command output.

Store screenshots in a `screenshots/` directory if desired and remove any sensitive information before committing them.

## Conclusion

This project demonstrates a complete local DevOps workflow from source control to container image publication and Kubernetes deployment, with GitOps-based continuous deployment and TLS termination. The original Wisecow application remains unchanged in functionality, and its original application port is preserved.

## Author

**Abdul Razak** — DevOps and Cloud Computing project

GitHub: https://github.com/AbdulRKY

Original application credit: https://github.com/nyrahul/wisecow
