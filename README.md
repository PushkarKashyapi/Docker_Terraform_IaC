# Secure Vault --- Production-Style DevOps Project

> A secure text encryption and decryption application deployed on AWS
> EKS using Docker, Kubernetes, Terraform, and GitHub Actions.

```{=html}
<!--
README tip:
- Replace the two workflow image placeholders below with your actual screenshots.
- Example: ![Application CI/CD workflow](docs/images/application-cicd.png)
- Example: ![Terraform workflow](docs/images/terraform-workflow.png)
-->
```
## Table of Contents

-   [Project Overview](#project-overview)
-   [How the Application Works](#how-the-application-works)
-   [Application Architecture](#application-architecture)
-   [Docker: Containerization and Image
    Security](#docker-containerization-and-image-security)
-   [Kubernetes: Deployment and
    Orchestration](#kubernetes-deployment-and-orchestration)
-   [Traffic Management and Load
    Balancing](#traffic-management-and-load-balancing)
-   [Autoscaling and Reliability](#autoscaling-and-reliability)
-   [Monitoring and Observability](#monitoring-and-observability)
-   [Terraform: Infrastructure as
    Code](#terraform-infrastructure-as-code)
-   [CI/CD with GitHub Actions](#cicd-with-github-actions)
-   [Security Practices](#security-practices)
-   [Technology Stack](#technology-stack)
-   [Tools and Their Purpose](#tools-and-their-purpose)
-   [Repository Structure](#repository-structure)
-   [Local Development](#local-development)
-   [Deployment Flow](#deployment-flow)
-   [Production Practices Summary](#production-practices-summary)

------------------------------------------------------------------------

## Project Overview

Secure Vault is a Node.js application that allows users to encrypt and
decrypt text through API endpoints. The application is designed and
deployed using production-oriented DevOps practices commonly used by
engineering teams in startups and large organizations.

The project covers the application lifecycle end to end:

1.  Organizing the application into modular routes, controllers, and
    configuration.
2.  Building a Docker image using a production-focused image build.
3.  Publishing versioned images to Amazon Elastic Container Registry
    (ECR).
4.  Deploying and managing workloads on Amazon Elastic Kubernetes
    Service (EKS).
5.  Applying Kubernetes reliability, scaling, and security
    configurations.
6.  Provisioning AWS infrastructure and Kubernetes resources through
    Terraform.
7.  Automating application delivery and infrastructure changes with
    GitHub Actions.

The goal is not only to run an application in the cloud, but also to
understand how application code, containers, infrastructure, deployment,
security, and operations fit together.

## How the Application Works

### Modular application structure

The application code is separated by responsibility instead of putting
all logic in one file. This makes the code easier to maintain, test,
debug, and extend.

  -----------------------------------------------------------------------
  Component                           Responsibility
  ----------------------------------- -----------------------------------
  `app.js`                            Creates the Express application,
                                      loads middleware, registers routes,
                                      and starts the server.

  `routes/`                           Defines API endpoints and maps
                                      requests to the correct controller
                                      functions.

  `controllers/`                      Contains the encryption and
                                      decryption business logic.

  `config/`                           Holds application configuration and
                                      supporting setup where required.

  `package.json`                      Defines application metadata,
                                      scripts, and dependencies.

  `.env`                              Supplies local environment-specific
                                      values; it is not committed to Git.
  -----------------------------------------------------------------------

### Encryption and decryption flow

Secure Vault provides two main operations:

-   **Encryption:** Accepts plain text and converts it into encrypted
    data.
-   **Decryption:** Accepts the encrypted payload and reconstructs the
    original text when the correct secret is supplied.

The encryption controller uses authenticated encryption (AES-256-GCM)
with key derivation using `scrypt`. A random salt and initialization
vector (IV) are used as part of the encryption process. The resulting
encoded ciphertext is divided into four groups for the application's
split-payload representation.

At a high level, the flow is:

``` text
Client
  |
  | POST /api/encrypt
  v
Express Route
  |
  v
Encryption Controller
  |
  | Derive key + generate salt/IV
  | Encrypt using AES-256-GCM
  | Encode and split ciphertext
  v
Four-part encrypted payload
```

For decryption, the application receives the encrypted payload, combines
the required parts, derives the key using the supplied secret and stored
salt, and verifies/decrypts the data using the authentication
information.

``` text
Client
  |
  | POST /api/decrypt
  v
Express Route
  |
  v
Decryption Controller
  |
  | Reassemble encrypted data
  | Derive key + use IV and auth tag
  | Verify and decrypt
  v
Original plain text
```

AES-GCM provides confidentiality and integrity verification. Splitting
the encoded ciphertext into four groups is an application-level
representation; it should not be described as four independent
encryption keys or as a substitute for key management.

### Main API endpoints

  -----------------------------------------------------------------------
  Method                  Endpoint                Purpose
  ----------------------- ----------------------- -----------------------
  `GET`                   `/`                     Basic application
                                                  response.

  `GET`                   `/health`               Liveness/health
                                                  endpoint used to check
                                                  that the application
                                                  process is responding.

  `GET`                   `/ready`                Readiness endpoint,
                                                  where configured, for
                                                  determining whether the
                                                  application can receive
                                                  traffic.

  `POST`                  `/api/encrypt`          Encrypts the supplied
                                                  text and returns the
                                                  four-part encrypted
                                                  representation.

  `POST`                  `/api/decrypt`          Decrypts a valid
                                                  encrypted payload.
  -----------------------------------------------------------------------

> **Security note:** Encryption secrets and other credentials must be
> supplied through secure configuration. Never commit real `.env` files,
> encryption keys, passwords, or Kubernetes Secret values to the
> repository.

## Application Architecture

The project separates application delivery from infrastructure
management.

``` text
                         Developer
                             |
                             v
                       GitHub Repository
                             |
                 +-----------+-----------+
                 |                       |
                 v                       v
          Application CI/CD       Terraform Workflows
                 |                       |
           Build Docker Image       Provision / Update
                 |                  AWS Infrastructure
                 v                       |
            Amazon ECR                   |
                 |                       |
                 v                       v
                 +----------> Amazon EKS
                                  |
                            Kubernetes
                                  |
                         Backend Deployment
                           /            \
                         Pod            Pod
                           \            /
                            Service
                               |
                            Ingress
                               |
                        AWS Load Balancer
                               |
                             Users
```

## Docker: Containerization and Image Security

Docker packages the application and its runtime dependencies into a
portable image. This keeps the application environment consistent
between development, CI, and deployment.

### Production-focused image build

The Docker build is structured around separate stages:

1.  **Dependency/build stage:** Uses the Node.js base image, copies the
    dependency manifests, and installs the required packages with
    `npm ci`. This gives a repeatable dependency installation based on
    `package-lock.json`.
2.  **Production runtime stage:** Starts from the selected runtime image
    and copies only the application files and production dependencies
    required to run the service. Development-only dependencies and
    build-time files are not required in the final runtime image.
3.  **Non-root execution:** Creates and uses an unprivileged application
    user instead of running the Node.js process as root.
4.  **Application startup:** Exposes the application port and starts the
    service using the production npm script.

The project uses `node:20-alpine` as a lightweight Node.js base image
and `npm ci --omit=dev` for production dependency installation in the
runtime stage.

### Docker production practices

  -----------------------------------------------------------------------
  Practice                            Why it is used
  ----------------------------------- -----------------------------------
  Multi-stage build                   Keeps build-time steps separate
                                      from the final runtime image.

  Lightweight base image              Reduces unnecessary packages and
                                      image footprint.

  `npm ci`                            Installs dependencies consistently
                                      from the lock file.

  Production-only dependencies        Avoids shipping development
                                      packages in the runtime image.

  Non-root user                       Reduces the impact of a compromised
                                      application process.

  `.dockerignore`                     Excludes files such as `.env`,
                                      `node_modules`, `.git`, and local
                                      artifacts from the build context.

  Environment-based configuration     Keeps environment-specific values
                                      outside the image.

  Versioned image tags                Makes releases identifiable and
                                      supports controlled rollbacks.

  Amazon ECR                          Stores private Docker images for
                                      deployment to EKS.
  -----------------------------------------------------------------------

The application image is built from the `application/` directory and
pushed to the `secure-vault` ECR repository. The CI/CD design uses the
Git commit SHA as an immutable image tag so a deployed image can be
traced to its source revision.

## Kubernetes: Deployment and Orchestration

Amazon EKS provides the managed Kubernetes control plane, while the
worker nodes run the application Pods. Kubernetes manages scheduling,
health, service discovery, and workload recovery.

### Deployment and Services

-   **Deployment:** Defines and manages the backend Pods.
-   **Replicas:** Runs multiple backend Pod instances for availability.
-   **Rolling updates:** Replaces old Pods gradually when a new
    application version is deployed.
-   **Service:** Provides a stable internal endpoint for backend Pods.
-   **Namespace:** Keeps application resources grouped in the
    `production` namespace.
-   **ConfigMap:** Separates non-sensitive configuration from the
    container image.
-   **Secret:** Provides a Kubernetes resource for sensitive
    configuration. Secret values still require appropriate protection
    and access controls.
-   **StatefulSet:** Used for MongoDB because it is a stateful workload
    that needs stable identity and storage.
-   **PersistentVolumeClaim (PVC):** Requests persistent storage for
    MongoDB data.

### Health checks

Kubernetes uses probes to decide whether containers are healthy and
ready to serve traffic.

  -----------------------------------------------------------------------
  Probe                   Purpose                 Behaviour
  ----------------------- ----------------------- -----------------------
  Liveness probe          Checks whether the      An unhealthy container
                          application process is  can be restarted.
                          alive.                  

  Readiness probe         Checks whether the      An unready Pod is
                          application is ready to removed from Service
                          receive requests.       endpoints until it
                                                  becomes ready.
  -----------------------------------------------------------------------

The application health endpoints are used by the probe configuration.
Readiness and liveness checks serve different purposes and should be
configured independently.

### Resource management

CPU and memory requests and limits are configured for workloads:

-   **Requests** reserve the resources Kubernetes uses when scheduling
    Pods.
-   **Limits** cap the resources a container can consume.
-   Resource requests also provide the baseline used by
    resource-utilization-based autoscaling.

### Kubernetes security and reliability practices

-   Run application containers as a non-root user.
-   Use resource requests and limits.
-   Keep sensitive values out of application images and source control.
-   Use namespace separation for production resources.
-   Apply Network Policies to restrict permitted Pod-to-Pod
    communication.
-   Use Pod Disruption Budgets (PDBs) to limit voluntary disruptions to
    the application.
-   Use readiness and liveness probes to improve workload health
    management.
-   Use dedicated Kubernetes Service resources instead of depending on
    individual Pod IP addresses.

## Traffic Management and Load Balancing

External traffic is routed into the cluster through Kubernetes Ingress
and the AWS Load Balancer Controller.

1.  A Kubernetes Ingress resource declares how external HTTP/HTTPS
    traffic should reach the application.
2.  The AWS Load Balancer Controller watches Ingress resources.
3.  The controller provisions and configures an AWS Application Load
    Balancer (ALB).
4.  The ALB forwards requests to the configured Kubernetes Service and
    its healthy backend targets.
5.  Kubernetes Services distribute traffic to eligible backend Pods.

This separates public traffic entry from individual application Pods and
provides a stable entry point for the application.

### HTTPS

The HTTPS design uses AWS Certificate Manager (ACM) certificates with
the AWS load balancer configuration. A custom domain can point to the
ALB, allowing clients to access the application through a trusted TLS
endpoint.

> Configure and verify the ACM certificate, DNS record, and HTTPS
> listener in the target environment before describing HTTPS as live in
> production.

## Autoscaling and Reliability

### Horizontal Pod Autoscaler (HPA)

The backend HPA automatically adjusts the number of backend Pods based
on observed resource utilization.

The project configuration uses:

  Setting                     Configuration
  --------------------------- ---------------------------
  Minimum replicas            `2`
  Maximum replicas            `4`
  CPU utilization target      `60%` of requested CPU
  Memory utilization target   `75%` of requested memory

The Metrics Server supplies CPU and memory metrics used by the HPA. When
resource utilization increases, HPA can increase the number of backend
Pods up to the configured maximum. When utilization falls, it can scale
the workload down while respecting the minimum replica count.

### Pod Disruption Budget

A PDB helps preserve application availability during voluntary
disruptions, such as maintenance or node draining. It does not prevent
every possible outage, and it does not replace multiple replicas or
application health checks.

### Node group capacity

The EKS managed node group provides the worker capacity on which Pods
are scheduled. Node capacity and Pod capacity must be planned together:
HPA can request more Pods, but the cluster needs enough available CPU,
memory, and Pod slots to schedule them.

## Monitoring and Observability

Monitoring was explored as part of the project's operations layer.

  -----------------------------------------------------------------------
  Tool                                Role
  ----------------------------------- -----------------------------------
  Metrics Server                      Supplies resource metrics to
                                      Kubernetes components such as HPA.

  Prometheus                          Collects and stores metrics for
                                      monitoring and alerting.

  Grafana                             Visualizes metrics through
                                      dashboards.

  Alertmanager                        Handles and routes alerts generated
                                      from Prometheus alerting rules.

  `kubectl top`                       Provides a quick view of current
                                      node and Pod CPU/memory usage.

  Kubernetes probes                   Provide application health signals
                                      to Kubernetes.

  ALB target health checks            Help verify whether load balancer
                                      targets are healthy.
  -----------------------------------------------------------------------

Prometheus, Grafana, and Alertmanager configurations were prepared and
explored. Their full deployment is dependent on available cluster
capacity and should be verified before treating the monitoring stack as
active. Metrics Server and `kubectl top` were used to inspect cluster
resource utilization.

## Terraform: Infrastructure as Code

Terraform is used to define and manage infrastructure through
version-controlled configuration files. Instead of creating AWS
resources manually one by one in the AWS Console, the infrastructure is
described declaratively and Terraform calculates the changes required to
reach the desired state.

### Why Terraform is used

-   Infrastructure definitions are version-controlled alongside the
    project.
-   Changes can be reviewed with `terraform plan` before they are
    applied.
-   Resources can be recreated consistently from configuration and
    state.
-   Dependencies between resources are evaluated through Terraform's
    dependency graph.
-   Infrastructure changes can be automated through CI/CD.
-   The same configuration can be maintained and reviewed by multiple
    team members.

### Two independent Terraform roots

The project separates AWS infrastructure from Kubernetes resource
management into two Terraform roots. This keeps their responsibilities
and state management independent.

  -----------------------------------------------------------------------
  Terraform root                      Manages
  ----------------------------------- -----------------------------------
  `terraform/`                        AWS infrastructure: VPC,
                                      networking, IAM, ECR, EKS, managed
                                      node groups, and AWS add-ons.

  `terraform/kubernetes/`             Kubernetes resources and Helm
                                      releases inside the EKS cluster.
  -----------------------------------------------------------------------

### Root 1: AWS infrastructure

The main `terraform/` directory defines the cloud foundation.

  -----------------------------------------------------------------------
  File                                Responsibility
  ----------------------------------- -----------------------------------
  `providers.tf`                      Configures Terraform providers and
                                      AWS region.

  `main.tf`                           Defines shared Terraform
                                      configuration and core
                                      infrastructure resources.

  `vpc.tf`                            Defines VPC networking and related
                                      network resources.

  `eks.tf`                            Defines the EKS cluster and managed
                                      worker node group.

  `ecr.tf`                            Defines the private ECR repository
                                      used to store application images.

  `iam.tf`                            Defines IAM roles and policies
                                      required by AWS services and
                                      workloads.

  `addons.tf`                         Defines supporting EKS add-ons and
                                      integrations.

  `outputs.tf`                        Exposes useful infrastructure
                                      values after provisioning.
  -----------------------------------------------------------------------

Terraform builds the required AWS foundation, including the VPC,
networking, IAM permissions, ECR repository, EKS control plane, and
worker node group. Resource references and dependencies help Terraform
determine the correct creation and update order.

### Root 2: Kubernetes resources

The `terraform/kubernetes/` root manages resources after the EKS cluster
is available.

It uses the Kubernetes provider to manage Kubernetes objects and the
Helm provider to install chart-based components. Kubernetes YAML files
remain organized under the repository's `kubernetes/` directory.

The configuration uses Terraform functions such as:

-   `file()` to read configuration files where appropriate.
-   `yamldecode()` to convert YAML content into Terraform values.
-   `templatefile()` to render Kubernetes YAML templates with dynamic
    values, such as the ECR image URI and image tag.
-   Kubernetes manifest resources to apply and track supported
    Kubernetes objects.
-   Helm releases to manage chart-based installations.

This approach allows Kubernetes configuration to remain readable as YAML
while Terraform controls how those resources are applied.

### Terraform workflow and state

The standard Terraform lifecycle used by the project is:

``` text
Terraform Configuration
          |
          v
    terraform init
          |
          v
     terraform fmt
          |
          v
   terraform validate
          |
          v
    terraform plan
          |
          v
 Review planned changes
          |
          v
    terraform apply
          |
          v
 Infrastructure updated
```

  -----------------------------------------------------------------------
  Command                             Purpose
  ----------------------------------- -----------------------------------
  `terraform init`                    Initializes the working directory
                                      and downloads required providers.

  `terraform fmt`                     Formats Terraform configuration
                                      consistently.

  `terraform validate`                Checks the configuration for syntax
                                      and internal consistency.

  `terraform plan`                    Previews proposed infrastructure
                                      changes.

  `terraform apply`                   Applies the approved changes.

  `terraform output`                  Displays configured output values.

  `terraform state`                   Inspects or manages Terraform's
                                      state representation.
  -----------------------------------------------------------------------

Terraform state records the relationship between configuration and real
infrastructure. The two Terraform roots must use separate state. For
team or CI/CD use, configure a shared remote backend with access
controls, encryption, and state locking rather than relying on a
developer's local state file.

Provider lock files (`.terraform.lock.hcl`) are committed so that local
development and CI use consistent provider selections. State files,
saved plan files, local `.terraform/` directories, and secret variable
files are excluded from Git.

> **Important:** A remote backend must be configured and migrated before
> relying on GitHub-hosted runners for Terraform plan/apply. A fresh CI
> runner does not automatically have a developer's local state file.

## CI/CD with GitHub Actions

GitHub Actions automates application delivery and infrastructure
changes. The project uses three separate workflows so that application
releases, AWS infrastructure changes, and Kubernetes configuration
changes have distinct triggers and responsibilities.

### Workflow 1 --- Application CI/CD

**File:** `.github/workflows/deployment.yml`

**Trigger:** Changes under `application/` or a manual workflow dispatch.

``` text
Push application changes to main
             |
             v
       Checkout code
             |
             v
       Setup Node.js
             |
             v
       Install dependencies
             |
             v
          Run tests
             |
             v
       Login to Amazon ECR
             |
             v
       Build Docker image
             |
             v
       Push image to ECR
             |
             v
     Configure kubectl / EKS
             |
             v
   Update backend Deployment
             |
             v
     Verify rollout status
```

The image tag is based on the Git commit SHA. This gives each build a
traceable identifier and avoids relying only on mutable tags such as
`latest`.

### Workflow 2 --- AWS infrastructure Terraform

**File:** `.github/workflows/terraform-infrastructure.yml`

**Trigger:** Changes to Terraform files directly under `terraform/` or a
manual workflow dispatch.

``` text
Infrastructure configuration changes
                 |
                 v
            Checkout
                 |
                 v
        Configure AWS identity
                 |
                 v
           terraform init
                 |
                 v
        terraform fmt -check
                 |
                 v
         terraform validate
                 |
                 v
          terraform plan
                 |
                 v
        Upload saved plan
                 |
                 v
       Production approval
                 |
                 v
         terraform apply
```

This workflow manages the AWS infrastructure root and does not handle
routine application image releases.

### Workflow 3 --- Kubernetes Terraform

**File:** `.github/workflows/terraform-kubernetes.yml`

**Trigger:** Changes under `kubernetes/` or `terraform/kubernetes/`, or
a manual workflow dispatch.

``` text
Kubernetes manifest / Terraform changes
                    |
                    v
                Checkout
                    |
                    v
          Configure AWS identity
                    |
                    v
              terraform init
                    |
                    v
           terraform fmt -check
                    |
                    v
            terraform validate
                    |
                    v
              terraform plan
                    |
                    v
            Upload saved plan
                    |
                    v
           Production approval
                    |
                    v
              terraform apply
```

### CI/CD security and release controls

-   GitHub Actions uses narrowly scoped workflow permissions.
-   AWS authentication is designed around GitHub OIDC role assumption
    instead of storing long-lived AWS access keys.
-   AWS role information is stored as a GitHub Secret; non-sensitive
    settings such as region, ECR repository name, and EKS cluster name
    are stored as GitHub Variables.
-   Terraform plan and apply are separated so changes can be reviewed
    before applying.
-   The apply job uses the saved plan generated by the plan job.
-   GitHub Environment protection can require approval before production
    apply jobs proceed.
-   Concurrency groups help prevent overlapping runs for the same
    Terraform root.
-   Application image tags use the Git commit SHA to make releases
    traceable.

**Deployment prerequisite:** The GitHub Actions identity must have
permission to push to ECR and access the EKS cluster. The EKS API
endpoint must also be reachable from the runner. The cluster's access
entry or Kubernetes authorization must permit the deployment identity to
update the backend Deployment. These are separate from simply
configuring AWS credentials.

### Workflow screenshots

Add your actual GitHub Actions workflow screenshots in the two sections
below.

#### Application CI/CD workflow

```{=html}
<!-- Replace this placeholder with your first workflow image. -->
```
![Application CI/CD workflow](docs/images/application-cicd-workflow.png)

#### Terraform infrastructure and Kubernetes workflow

```{=html}
<!-- Replace this placeholder with your second workflow image. -->
```
![Terraform workflow](docs/images/terraform-workflow.png)

## Security Practices

Security is applied across the application, container, cloud, and
Kubernetes layers.

  -----------------------------------------------------------------------
  Layer                               Practice
  ----------------------------------- -----------------------------------
  Application                         AES-256-GCM authenticated
                                      encryption and key derivation using
                                      `scrypt`.

  Source control                      `.gitignore` excludes `.env`,
                                      credentials, state files, and
                                      generated artifacts.

  Docker                              Lightweight base image, production
                                      dependencies, non-root runtime, and
                                      `.dockerignore`.

  Image registry                      Private Amazon ECR repository and
                                      traceable image tags.

  AWS                                 IAM roles and policies follow
                                      least-privilege principles.

  GitHub Actions                      OIDC-based AWS role assumption
                                      rather than long-lived AWS access
                                      keys.

  Kubernetes                          Namespace isolation, non-root
                                      execution, resource limits,
                                      Secrets, and Network Policies.

  Availability                        Readiness/liveness probes, multiple
                                      replicas, rolling updates, and PDB.

  Infrastructure                      Terraform plan review before apply
                                      and separate state for separate
                                      roots.
  -----------------------------------------------------------------------

Security configurations should be reviewed continuously. For production,
also protect Terraform remote state, restrict who can read CI artifacts
and secrets, scan images and dependencies, rotate credentials, and
verify cluster/network access rules.

## Technology Stack

  -----------------------------------------------------------------------
  Category                            Technologies
  ----------------------------------- -----------------------------------
  Application runtime                 Node.js 20

  Backend framework                   Express.js

  Application language                JavaScript

  Encryption                          AES-256-GCM, `scrypt`, random salt
                                      and IV

  Containerization                    Docker

  Container image                     Alpine-based Node.js image

  Container registry                  Amazon ECR

  Cloud provider                      AWS

  Kubernetes platform                 Amazon EKS

  Orchestration                       Kubernetes

  Traffic management                  Kubernetes Service, Ingress, AWS
                                      Load Balancer Controller, ALB

  Autoscaling                         Kubernetes HPA, Metrics Server

  Persistent workloads                StatefulSet, PersistentVolumeClaim

  Infrastructure as Code              Terraform

  Kubernetes package management       Helm

  CI/CD                               GitHub Actions

  Monitoring stack                    Prometheus, Grafana, Alertmanager
                                      (configuration prepared /
                                      deployment subject to cluster
                                      capacity)

  Version control                     Git and GitHub
  -----------------------------------------------------------------------

## Tools and Their Purpose

  -----------------------------------------------------------------------
  Tool                                How it is used in this project
  ----------------------------------- -----------------------------------
  Visual Studio Code                  Editing application code,
                                      Dockerfiles, YAML, and Terraform
                                      configuration.

  Git                                 Tracking source code and
                                      infrastructure changes.

  GitHub                              Hosting the repository and managing
                                      pull/push-based collaboration.

  GitHub Actions                      Automating tests, image builds, ECR
                                      publishing, deployment, and
                                      Terraform workflows.

  Docker CLI                          Building, tagging, and running
                                      container images.

  Amazon ECR                          Hosting private application
                                      container images.

  AWS CLI                             Authenticating to AWS, inspecting
                                      resources, and configuring EKS
                                      kubeconfig.

  `kubectl`                           Inspecting and managing Kubernetes
                                      workloads, services, and rollouts.

  Helm                                Installing and managing Kubernetes
                                      chart releases.

  Terraform CLI                       Formatting, validating, planning,
                                      and applying infrastructure
                                      configuration.

  Metrics Server                      Providing resource metrics for HPA
                                      and `kubectl top`.

  Prometheus                          Metrics collection and monitoring
                                      configuration.

  Grafana                             Metrics dashboards and
                                      visualization configuration.

  Alertmanager                        Alert routing configuration.
  -----------------------------------------------------------------------

## Repository Structure

The repository is organized by responsibility:

``` text
Secure-Vault/
│
├── application/
│   ├── src/
│   │   ├── routes/
│   │   ├── controllers/
│   │   └── config/
│   ├── Dockerfile
│   ├── .dockerignore
│   ├── package.json
│   └── package-lock.json
│
├── kubernetes/
│   ├── namespace.yml
│   ├── backend/
│   │   ├── deployment.yml
│   │   ├── service.yml
│   │   ├── configmap.yml
│   │   ├── secret.yml
│   │   ├── hpa.yaml
│   │   ├── pdb.yaml
│   │   └── network-policy.yaml
│   ├── worker/
│   ├── mongodb/
│   │   ├── statefulset.yaml
│   │   ├── service.yaml
│   │   └── pvc.yaml
│   ├── ingress/
│   └── monitoring/
│       ├── prometheus-values.yaml
│       ├── grafana-values.yaml
│       └── alertmanager-values.yaml
│
├── terraform/
│   ├── providers.tf
│   ├── main.tf
│   ├── vpc.tf
│   ├── eks.tf
│   ├── ecr.tf
│   ├── iam.tf
│   ├── addons.tf
│   ├── outputs.tf
│   ├── .terraform.lock.hcl
│   └── kubernetes/
│       ├── providers.tf
│       ├── main.tf
│       ├── variables.tf
│       └── .terraform.lock.hcl
│
├── ansible/
│   └── playbooks/
│
├── .github/
│   └── workflows/
│       ├── deployment.yml
│       ├── terraform-infrastructure.yml
│       └── terraform-kubernetes.yml
│
└── .gitignore
```

> The exact filenames can vary as the project evolves. Keep this tree
> synchronized with the actual repository before publishing the README.

## Local Development

### Prerequisites

-   Node.js 20
-   npm
-   Docker
-   Git

### Run the application locally

``` bash
# Move into the application directory
cd application

# Install dependencies
npm ci

# Create a local .env file with the required application settings
# Do not commit this file.

# Start the application using the script defined in package.json
npm start
```

The API listens on the configured application port (3000 by default in
this project).

### Build and run with Docker

From the repository root:

``` bash
# Build the image
docker build -t secure-vault:local ./application

# Run the container
docker run -d \
  --name secure-vault \
  -p 3000:3000 \
  --env-file application/.env \
  secure-vault:local

# View logs
docker logs -f secure-vault

# Stop and remove the container
docker stop secure-vault
docker rm secure-vault
```

### Useful Kubernetes commands

``` bash
# Configure kubectl for the EKS cluster
aws eks update-kubeconfig \
  --region us-east-1 \
  --name secure-vault-eks

# View resources in the production namespace
kubectl get all -n production

# View backend Pods
kubectl get pods -n production -o wide

# Inspect the backend Deployment
kubectl describe deployment backend -n production

# Check HPA status
kubectl get hpa -n production

# View node resource usage
kubectl top nodes

# View Pod resource usage
kubectl top pods -n production

# Follow backend logs
kubectl logs -f deployment/backend -n production

# Check rollout status
kubectl rollout status deployment/backend -n production
```

### Useful Terraform commands

Run these from the relevant Terraform root:

``` bash
terraform init
terraform fmt -recursive
terraform validate
terraform plan
terraform apply
```

Use the AWS infrastructure root for AWS resources and
`terraform/kubernetes/` for Kubernetes resources. Review the plan before
applying changes.

## Deployment Flow

The overall delivery process is:

1.  A developer changes application code and pushes it to the `main`
    branch.
2.  GitHub Actions installs dependencies and runs the configured tests.
3.  The workflow builds a Docker image and tags it with the Git commit
    SHA.
4.  The image is pushed to the private Amazon ECR repository.
5.  The deployment workflow updates the backend Deployment to use the
    new image.
6.  Kubernetes performs a rolling update and the workflow checks rollout
    status.
7.  Infrastructure changes are handled separately through the AWS
    Terraform workflow.
8.  Kubernetes manifest and Helm configuration changes are handled
    through the Kubernetes Terraform workflow.
9.  Terraform changes are reviewed through a plan and applied through
    the protected deployment process.

## Production Practices Summary

  -----------------------------------------------------------------------
  Area                                Practices demonstrated
  ----------------------------------- -----------------------------------
  Application design                  Modular routes/controllers,
                                      separation of concerns,
                                      environment-based configuration.

  Encryption                          AES-256-GCM, `scrypt` key
                                      derivation, random salt and IV,
                                      authenticated decryption.

  Docker                              Multi-stage build approach,
                                      lightweight base image, production
                                      dependencies, non-root runtime,
                                      `.dockerignore`.

  Registry                            Private ECR repository, versioned
                                      and commit-specific image tags.

  Kubernetes                          Deployments, replicas, Services,
                                      namespace isolation, rolling
                                      updates.

  Health and reliability              Liveness/readiness probes, PDB,
                                      resource requests and limits.

  Scaling                             HPA, Metrics Server, managed node
                                      group capacity planning.

  Storage                             MongoDB StatefulSet and PVC.

  Networking                          Ingress, AWS Load Balancer
                                      Controller, ALB, Network Policies.

  Security                            Non-root containers, Kubernetes
                                      Secrets, IAM, OIDC design, Git
                                      ignore rules.

  Infrastructure                      Terraform IaC, separate roots,
                                      provider lock files,
                                      plan/validate/apply lifecycle.

  Automation                          GitHub Actions workflows for
                                      application deployment and
                                      infrastructure changes.

  Observability                       Metrics Server, `kubectl top`, and
                                      Prometheus/Grafana/Alertmanager
                                      configuration.
  -----------------------------------------------------------------------

------------------------------------------------------------------------

## Project Status and Production Readiness

This is a hands-on project that implements and explores production-style
patterns. Some capabilities depend on final environment configuration
and should be verified before calling the entire setup production-ready.

-   **Implemented and exercised:** Docker image builds, AWS EKS
    infrastructure, Kubernetes backend deployment and Services, HPA,
    Metrics Server, AWS Load Balancer Controller/ALB integration, and
    Terraform-managed infrastructure.
-   **Configured or prepared:** GitHub Actions workflows,
    Prometheus/Grafana/Alertmanager configuration, and
    HTTPS/custom-domain integration.
-   **Before production use:** Verify remote Terraform state and
    locking, GitHub OIDC trust and EKS access, deployment ownership
    between Terraform and CI/CD, secret storage and rotation,
    image/dependency scanning, TLS/DNS configuration, monitoring
    rollout, backups, and recovery procedures.

The project demonstrates how application development, containerization,
cloud infrastructure, Kubernetes orchestration, security, and CI/CD work
together in a modern DevOps workflow.
