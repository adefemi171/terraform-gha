<h1 align="center">TERRAFORM GHA (GitHub Actions) Runners</h1>

## Getting Started

This Terraform project allows user create a Kubernetes Cluster with [GitHub Action Runner Controller](https://github.com/actions/actions-runner-controller) installed running on any cloud provider (currently support AWS) or locally using [Kubernetes-in-Docker](https://github.com/kubernetes-sigs/kind) (KIND) or [Minikube](https://github.com/kubernetes/minikube).

It supports two main use cases:

1. **DinD (Docker in Docker):** Deploying GitHub Actions Runner using Docker in Docker as the Container Mode.
1. **Kubernetes:** Deploying GitHub Actions Runner using Kubernetes as the Container Mode.

The project currently supports running GitHub Actions Runner on the following platforms:

1. **AWS EKS:** Deploying GitHub Actions Runner Controller on AWS EKS.
1. **KinD:** Deploying GitHub Actions Runner Controller on KinD.
1. **Minikube:** Deploying GitHub Actions Runner Controller on Minikube.

> [!IMPORTANT]
> Before running the Terraform commands, make sure to update the `terraform.tfvars` file with the right `githubConfigUrl` and `github_token`. Lastly, if you will be using GitHub ARC images, make sure to login to the GitHub Container Registry (GHCR) using the `docker login ghcr.io -u username -p accesstoken` command.

## Supported Providers

Building for all available cloud and deployment platforms is the main goal of this project. Any user should be able to deploy the same tools and simply switch between cloud providers and runtime environments (Windows or Linux).

Currently a lot of work is been done around EKS, KinD, Minikube

This project will be supporting the following providers:

- [x] [AWS](https://aws.amazon.com/)
- [ ] [GCP](https://cloud.google.com/)
- [ ] [Azure](https://azure.microsoft.com/en-us)
- [ ] [Oracle Cloud](https://www.oracle.com/cloud/)
- [ ] [IBM Cloud](https://www.ibm.com/cloud)
- [ ] [Digital Ocean](https://www.digitalocean.com/)
- [ ] [RedHat OpenShift](https://www.digitalocean.com/)
- [ ] [Kubernetes](https://kubernetes.io/)
  - [x] [EKS](https://aws.amazon.com/eks/)
  - [ ] [GKE](https://cloud.google.com/kubernetes-engine)
  - [ ] [AKS](https://azure.microsoft.com/en-us/products/kubernetes-service)
  - [ ] [OKE](https://www.oracle.com/cloud/cloud-native/container-engine-kubernetes/)
  - [ ] [IKS](https://www.ibm.com/cloud/kubernetes-service)
  - [ ] [DOKS](https://www.digitalocean.com/products/kubernetes)
  - [ ] [OpenShift](https://www.redhat.com/en/technologies/cloud-computing/openshift)

- [ ] Bare metal (such as [Hetzner](https://www.hetzner.com/de))
- [ ] [Openstack](https://www.openstack.org/)
- [x] [kind](https://kind.sigs.k8s.io/)
- [x] [minikube](https://minikube.sigs.k8s.io/)
- [ ] [k3s](https://k3s.io/)
- [ ] [Rancher](https://rancher.com/)

## Deploying to AWS EKS

The AWS setups run on **EKS Auto Mode**: AWS launches, patches and removes the
nodes, so there is no node group to manage. Runner nodes come from a node pool
that allows spot and on-demand instances, capped by `max_cpu`, and are removed
once they are empty, so an idle cluster costs only the control plane and the
NAT gateway.

| Directory | Container mode | Default `runs-on` label |
|---|---|---|
| [`aws/k8s`](aws/k8s) | Kubernetes (each job step in its own pod) | `arc-runners` |
| [`aws/dind`](aws/dind) | Docker-in-Docker (privileged sidecar) | `arc-dind` |

Both are built from the modules in [`aws/modules`](aws/modules):

- `network`: a VPC across three zones, one NAT gateway (or, with `nat_type = "instance"`, a small NAT instance), and a free S3 gateway endpoint.
- `eks-auto`: the cluster, with access entries instead of the `aws-auth` ConfigMap.
- `ci-nodes`: Auto Mode node pools on their own node class (disk size, network policy enforcement on), and EBS storage classes, as a local Helm chart. Auto Mode creates no storage class itself.
- `arc`: the Actions Runner Controller and its runner scale sets, authenticated as a GitHub App.
- `image-cache` (optional, not used by the examples): an ECR pull-through cache of public registries, plus `ecr.api` and `ecr.dkr` endpoints, so image pulls stay in the VPC and skip the NAT. Point your runner and job images at its `image_prefixes`:

  ```hcl
  module "image_cache" {
    source = "../modules/image-cache"

    name                = var.name
    node_role_name      = module.cluster.node_iam_role_name
    vpc_id              = module.network.vpc_id
    vpc_cidr            = var.vpc_cidr
    endpoint_subnet_ids = [module.network.private_subnet_ids[0]]
  }
  # public.ecr.aws/docker/library/alpine ->
  #   "${module.image_cache.image_prefixes["ecr-public"]}/docker/library/alpine"
  ```

### Keeping costs down

- **Spot pool breadth.** A `ci-nodes` pool asks for spot first and falls
  back to on-demand only when spot has no capacity for any type it allows.
  The defaults allow `m` and `r` types of generation 5 and up, which gives
  spot many capacity pools to choose from. Narrowing `instanceCategories`,
  raising `minGeneration` or pinning `instanceCpu` means more on-demand
  nodes. `memoryLimit` defaults to 8 GiB per vCPU so `r` types (more memory
  per vCPU) still fit, and `cpuLimit` caps the pool. A job on a reclaimed
  spot node fails and can be rerun.
- **Idle nodes.** `consolidateAfter` (5 minutes by default) removes an
  empty node. Shorter saves idle time; longer lets back-to-back jobs reuse
  a node.
- **One zone.** Traffic between zones is billed both ways. If runners pull
  a lot from each other, a cache or a NAT, keep them in one zone: set
  `zones` on the pool and pass that zone's subnet to `ci-nodes`. The
  control plane keeps its subnets in every zone.
- **NAT instance or gateway.** A NAT gateway bills per hour and per GB.
  `nat_type = "instance"` in the `network` module uses one small EC2
  instance instead, which costs only its hourly price but caps sustained
  throughput. The S3 gateway endpoint is free and keeps S3 traffic off NAT
  either way.
- **Control-plane logs.** EKS control-plane logs go to CloudWatch, which
  bills for ingestion and storage. Turn off the log types nobody reads.

### Requirements

- Terraform 1.17+ and the AWS CLI, signed in to the target account.
- A **GitHub App** installed on the repository or organization, with
  *Administration: read and write* (repository runners) or *Self-hosted
  runners: read and write* (organization runners). Store it in Secrets
  Manager as JSON:

  ```sh
  aws secretsmanager create-secret --name actions-runners/github-app \
    --secret-string "$(jq -n --arg id APP_ID --arg inst INSTALLATION_ID \
      --rawfile key app.private-key.pem \
      '{app_id: $id, installation_id: $inst, private_key: $key}')"
  ```

  The key is read at apply time and never goes in a variable. It does end
  up in Terraform state, so keep state in a private, encrypted bucket.

### Plan and apply

```sh
cd aws/k8s                                   # or aws/dind
cp terraform.tfvars.example terraform.tfvars # then edit it
cp backend.tf.example backend.tf             # optional: state in S3
terraform init
terraform plan
terraform apply
```

Set `api_allowed_cidrs` to your own address: the cluster API is public but
limited to it. `make plan-aws-k8s` and `make validate` (offline) help too.

Then use the label in a workflow:

```yaml
jobs:
  build:
    runs-on: arc-runners
```

Remove everything with `terraform destroy` in the same directory.

## Deploying to KinD

### Requirements for KinD

The following tools are required for deploying GitHub Actions Runner Controller on KinD:

- `docker` (up and running)
- `terraform` (1.0+)
- `helm` (3.0+)
- `kind`
- `make`

#### Using Container Mode as DinD in KinD

The bootstrapping and configuration of cluster can be performed with the command:

```sh
cd kind/dind
terraform init
terraform apply -var-file=terraform.tfvars
```

To update the cluster, there are variables that can be changed, and it is located in the [terraform.tfvars](kind/dind/terraform.tfvars).

#### Using Container Mode as Kubernetes in KinD

The bootstrapping and configuration of cluster can be performed with the command:

```sh
cd kind/k8s
terraform init
terraform apply -var-file=terraform.tfvars
```

To update the cluster, there are variables that can be changed, and it is located in the [terraform.tfvars](kind/k8s/terraform.tfvars).

## Deploying to Minikube

### Requirements for Minikube

The following tools are required for deploying GitHub Actions Runner Controller on Minikube:

- `docker` (up and running)
- `terraform` (1.0+)
- `helm` (3.0+)
- `minikube`
- `make`

#### Using Container Mode as DinD in Minikube

The bootstrapping and configuration of cluster can be performed with the command:

```sh
cd minikube/dind
terraform init
terraform apply -var-file=terraform.tfvars
```

To update the cluster, there are variables that can be changed, and it is located in the [terraform.tfvars](minikube/dind/terraform.tfvars).

#### Using Container Mode as Kubernetes in Minikube

The bootstrapping and configuration of cluster can be performed with the command:

```sh
cd minikube/k8s
terraform init
terraform apply -var-file=terraform.tfvars
```

To update the cluster, there are variables that can be changed, and it is located in the [terraform.tfvars](minikube/k8s/terraform.tfvars).

### Alternative: using Makefile

To simplify the execution of the commands, a `Makefile` is available and this is used to perform the `terraform` commands seamlessly. All you need to do is to type from the root folder:

```sh
make help
```

To create a GitHub Actions Runner on any of the platform currently supported, type:

```sh
make create-<platform>-<container_mode>
```

To delete the GitHub Actions Runner on any of the platform currently supported, type:

```sh
make cleanup-<platform>-<container_mode>
```

### Usage

Once the cluster is up and running, you can use the github actions runner in your workflow by changing the `runs-on` in your workflow file to the name of the runner you created.

```yaml
jobs:
  build:
    runs-on: self-hosted
```
