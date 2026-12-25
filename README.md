# End-to-End Delivery Pipelines: Jenkins, GitHub Actions and ArgoCD

A commit to the vProfile Java application is built, tested, packaged as a Docker image, pushed to Docker Hub and deployed to Kubernetes without any manual step. The build side exists twice, in Jenkins and in GitHub Actions. The deployment side is ArgoCD, which follows this repository (GitOps).

## How it works

```mermaid
flowchart LR
    Dev[git push] --> GH[(GitHub)]
    GH -->|webhook through smee.io| J[Jenkins<br/>Jenkinsfile]
    GH --> A[GitHub Actions<br/>delivery.yml]
    J -->|image| R[(Docker Hub)]
    A -->|image| R
    J -.->|new tag in gitops/| GH
    A -.->|new tag in gitops/| GH
    GH -->|read about every minute| C[ArgoCD]
    C -->|sync| K[Kubernetes<br/>Tomcat, MariaDB,<br/>Memcached, RabbitMQ]
    R -->|pull| K
```

1. Both pipelines run the same steps: **test**, **build**, **tag**, **push**. They use the same `app/Dockerfile`.
2. Every image gets a unique tag that says where it came from: `jenkins-12-ab12cd3` or `gha-12-ab12cd3` (tool, build number, commit).
3. One of the two then writes the new tag to `gitops/vprofile/kustomization.yaml` and commits it. The file `ci/deployer` says which one: `jenkins` or `github-actions`. If both did it, every commit would be deployed twice.
4. ArgoCD sees the commit within about two minutes and updates the cluster. The old version keeps serving until the new one answers `/health`.

The pipelines have no access to the cluster. ArgoCD pulls the change from Git, so Git is always the record of what is running.

## Folders

| Path | Content |
|---|---|
| `app/` | Application source, unit tests and the multi-stage Dockerfile |
| `Jenkinsfile` | The Jenkins pipeline |
| `.github/workflows/delivery.yml` | The GitHub Actions pipeline |
| `ci/` | Two scripts shared by the pipelines, and `ci/deployer` |
| `gitops/vprofile/` | What runs in the cluster. ArgoCD applies this folder |
| `argocd/` | ArgoCD installation and the `vprofile` Application |
| `jenkins/` | Jenkins image, plugins and configuration as code |
| `scripts/` | Set-up, validation and clean-up |

## Requirements

An Ubuntu machine with Docker (with the Compose and Buildx plugins), Minikube, kubectl, 4 CPUs 6 GB of memory and about 15 GB of free disk; a GitHub and a Docker Hub account.

## Set-up

1. **Tokens**
   - GitHub, a fine-grained token limited to this repository: *Contents* and *Webhooks*, both *read and write*.
   - Docker Hub, an access token: *Read & Write*.
   - In the GitHub repository, *Settings > Secrets and variables > Actions*: `DOCKERHUB_USER` and `DOCKERHUB_PASSWORD` (the token, not the account password).
2. **Everything else, one command in the VM:** `bash scripts/run-all.sh`. It asks for the two tokens, then starts Jenkins, adds the webhook, runs the first build, creates the cluster with ArgoCD, deploys and checks the result. It is safe to run again.

`run-all.sh` calls the other scripts in order. Each one can also be run alone: `check-vm.sh` (read-only), `setup-jenkins.sh`, `first-build.sh`, `create-cluster.sh`, `deploy.sh`, `validate.sh`.

| Page | Address |
|---|---|
| Application | http://192.168.56.40:30080 (demo login `admin_vp` / `admin_vp`) |
| ArgoCD | https://192.168.56.40:30443 |
| Jenkins | http://192.168.56.40:8090 |

## Demonstrations

| What | How | Result |
|---|---|---|
| Zero-touch delivery | Change a text in `app/src/main/webapp/WEB-INF/views/login.jsp`, commit, push | The login page shows the text and the new version |
| Failing test | Break an expected value in `HealthControllerTest.java`, push | The pipeline stops at *Test*; nothing is pushed or deployed |
| Self-healing | `bash scripts/self-heal-demo.sh` scales Tomcat to 0 by hand | ArgoCD puts it back to 1 |
| Rollback | `git revert` the last `deploy:` commit, push | ArgoCD returns to the previous image, with no rebuild |
| Switch the tool | Put `github-actions` in `ci/deployer`, push | The next version has a `gha-` tag |

## Results

| | |
|---|---|
| GitHub Actions run | ![GitHub Actions](docs/screenshots/01-github-actions.png) |
| Jenkins pipeline | ![Jenkins](docs/screenshots/02-jenkins-pipeline.png) |
| Images on Docker Hub | ![Docker Hub](docs/screenshots/03-dockerhub-tags.png) |
| Application in ArgoCD | ![ArgoCD](docs/screenshots/04-argocd-app.png) |
| Validation | ![Validation](docs/screenshots/05-validate.png) |
| Self-healing | ![Self-healing](docs/screenshots/06-self-heal.png) |
| A pushed change, live without a manual step | ![Zero touch](docs/screenshots/07-zero-touch.png) |
| Deployed by GitHub Actions | ![GitHub Actions deployment](docs/screenshots/08-github-actions-deploy.png) |

## Secrets

| Secret | Where it is kept |
|---|---|
| GitHub and Docker Hub tokens for Jenkins | `~/.delivery/jenkins.env` on the VM, readable only by its owner, and Jenkins credentials. Jenkins masks them in the build log |
| Docker Hub token for GitHub Actions | GitHub repository secrets |
| Git access for GitHub Actions | The temporary `GITHUB_TOKEN`; only the job that updates `gitops/` may write |
| Webhook secret | Jenkins and GitHub. Jenkins refuses a webhook without a valid signature |
| Database and RabbitMQ passwords | Random values created in the cluster by `scripts/create-secrets.sh` |

No secret value is stored in this repository. The demo login above is public on purpose.

## Jenkins or GitHub Actions

| | Jenkins | GitHub Actions |
|---|---|---|
| Runs on | Our own VM | GitHub's machines |
| Maintenance | Ours: updates, plugins, disk | None |
| Webhook | Needs a relay, because the VM is private | Built in |
| Reaching private systems | Yes | Only with a self-hosted runner |
| Secrets | Jenkins credentials | Repository secrets and a temporary Git token |
| When the VM is off | No builds | Still builds |

## Limits of this lab

- Jenkins uses the Docker service of the VM, which gives it full control of that VM. In production, builds belong on a separate agent.
- One Tomcat replica: login sessions are kept in the memory of the pod.
- ArgoCD uses a self-signed certificate, and the application is on plain HTTP.
- Webhook contents pass through the public smee.io service. The secret stops forged calls, but the relay is only suitable for a lab.
- Elasticsearch is not deployed, so its page in the application does not work.
- RabbitMQ has no permanent disk.

## Clean-up

`bash scripts/cleanup.sh` deletes the cluster and Jenkins. Afterwards revoke the two tokens.
