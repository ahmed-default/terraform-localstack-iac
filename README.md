# terraform-localstack-iac

A small AWS environment defined in Terraform and provisioned on a laptop against
**LocalStack**, with no AWS account and no bill. The same code points at real AWS
by changing one variable.

This is the second rung of my DevOps ladder. The first one put an existing
Node.js app behind a CI pipeline; this one builds the infrastructure underneath
such an app, with real Terraform state, a real plan/apply/destroy cycle, a
security scan, and CI that runs the whole thing on every push.

## What is real and what is emulated

Read this before trusting anything below.

| Part | Status |
| --- | --- |
| Terraform code, provider configuration, plan graph, state, apply and destroy | Real. Standard Terraform, standard AWS provider. |
| VPC, two subnets, internet gateway, route tables, security groups, S3 bucket with versioning/encryption/lifecycle/public-access-block, IAM role with an inline least-privilege policy, instance profile, two EC2 instances | Real AWS API calls, executed against LocalStack's emulation of those APIs. The resources exist inside LocalStack and Terraform manages their full lifecycle. |
| LocalStack itself | An emulator in one Docker container on `localhost:4566`. No traffic leaves the machine. |
| The EC2 instances | **Records in LocalStack's EC2 mock.** No VM boots, nothing runs, nothing listens on port 8080, there is no SSH and `user_data` never executes. The instance ids and IPs are made up. |
| Networking behaviour | **Not emulated.** Routes, subnet tiers and security-group rules are stored as configuration. No packets are routed, so "private subnet" means "no route object", not "verified unreachable". |
| Real AWS | **Never used.** Nothing in this repo has ever been applied to a real AWS account. The real-AWS path is one variable, and it is untested. |

Cost: **zero**. No AWS account, no card, no LocalStack account. The design
deliberately leaves out the two things that would cost money on real AWS (a NAT
gateway and a KMS customer-managed key), which is why the private subnet has no
egress and the bucket uses SSE-S3 instead of SSE-KMS.

## Layout

```
.
├── providers.tf      one provider block, switched between LocalStack and real AWS
├── versions.tf       Terraform and provider constraints
├── variables.tf      inputs, with validation on environment and AZ count
├── locals.tf         name prefix and common tags
├── network.tf        VPC, subnets, IGW, route tables, security groups
├── storage.tf        S3 bucket, versioning, SSE, public access block, lifecycle
├── iam.tf            assume-role policy, least-privilege policy, instance profile
├── compute.tf        web instance (public subnet) and worker instance (private)
├── outputs.tf        everything the next stage needs
├── dev.tfvars        dev sizing: 10.10.0.0/16, t3.micro, 8 GiB
├── prod.tfvars       prod sizing: 10.20.0.0/16, t3.small, 20 GiB
├── docker-compose.yml
├── Makefile
└── .github/workflows/terraform.yml
```

## Run it

Prerequisites: Docker with the `compose` plugin, Terraform >= 1.6 (verified with
1.17.3), GNU make, and `curl`. No AWS credentials.

```bash
make up        # start LocalStack and wait until its health endpoint answers
make plan      # dev by default
make apply
terraform output
make destroy   # tear the stack down
make down      # stop LocalStack and drop its volume
```

`make teardown` does `destroy` then `down` in one command, which is what you want
at the end of a session.

Prod uses the same code with a different variable file and its own workspace:

```bash
ENV=prod make plan
ENV=prod make apply
ENV=prod make destroy
```

`make plan`, `apply` and `destroy` select (or create) a Terraform workspace named
after `ENV`, so dev and prod state never overwrite each other. Workspaces are a
simple answer to environment separation, not the best one; see the limits below.

Other targets: `make fmt`, `make validate` (fmt check plus validate), `make scan`
(Checkov).

## Why LocalStack is pinned to 3.8.1

The image tag in `docker-compose.yml` and in CI is `localstack/localstack:3.8.1`
on purpose. Current LocalStack releases require a `LOCALSTACK_AUTH_TOKEN` to
start, and launching a real EC2 instance needs a paid plan. 3.8.1 is the last
community line that starts with no account at all and mocks EC2 at the API level,
which is exactly the behaviour this project relies on. Pinning also keeps local
runs and CI on the same behaviour.

## Environments

| | dev | prod |
| --- | --- | --- |
| VPC | 10.10.0.0/16 | 10.20.0.0/16 |
| Public subnet | 10.10.1.0/24 | 10.20.1.0/24 |
| Private subnet | 10.10.2.0/24 | 10.20.2.0/24 |
| Instance type | t3.micro | t3.small |
| Root volume | 8 GiB gp3, encrypted | 20 GiB gp3, encrypted |
| Bucket suffix | dev01 | prod01 |

## CI

`.github/workflows/terraform.yml` runs on every push to `main` and on pull
requests:

1. **fmt, validate, checkov** - `terraform fmt -check -recursive -diff`,
   `terraform init -backend=false`, `terraform validate`, then Checkov 3.4.15
   over the Terraform code. A failing check fails the job; the five skips in the
   code each carry a written reason.
2. **plan, apply, destroy against LocalStack** - LocalStack runs as a service
   container in the job. The job plans dev, applies it, checks that a second plan
   is empty, prints the outputs, and destroys the stack.

The LocalStack job is the part that matters: it proves the configuration applies
cleanly, not just that it parses.

## Two emulator limits this repo works around

LocalStack 3.8.1 does not serve two things this configuration wants, so both are
switched off when `use_localstack = true` and switched on for real AWS:

- **Root block device on the instances.** The provider fails with
  `collecting instance settings: couldn't find resource` when an `aws_instance`
  carries a `root_block_device` block, because LocalStack never reports the
  device back (localstack#6062). With LocalStack the block is not emitted, so the
  instances get whatever default volume the mock gives them. On real AWS the
  block is emitted with gp3 and encryption on.
- **The S3 lifecycle rule.** LocalStack accepts `PutBucketLifecycleConfiguration`
  but never returns the rules, so the provider waits three minutes and then
  fails. Against LocalStack the resource has `count = 0`; against real AWS it
  applies the abort-incomplete-multipart and noncurrent-version rules.

Both switches hang off the same `use_localstack` variable, so the real-AWS path
is unchanged. The cost is honest: CI proves the parts LocalStack can serve, and
these two are plan-only there. `terraform plan` still shows them in the graph,
and Checkov still scans them, because both are plain HCL.

## Design decisions

**Two subnets, one AZ each.** A public subnet whose route table sends 0.0.0.0/0
to the internet gateway, and a private subnet with an empty route table. The web
instance sits in the public subnet, the worker in the private one, and the worker
has no route off the VPC. That is what makes the two-subnet split do work instead
of being a diagram.

**No NAT gateway.** It would cost about 0.045 USD/hour plus data charges, and the
lab would gain a route it cannot test anyway. The private route table is created
and left empty, with a comment saying so.

**No public IPs on instances.** The subnet is public because of its route, not
because instances are exposed. `map_public_ip_on_launch` is false, and the app
port is open only inside the VPC (`allowed_app_cidr`). Exposing it is a one-line
change, and a load balancer would be the right way to do it.

**Security groups chain, they do not allow the world.** The worker's only ingress
is the web security group, on 8080, by group reference rather than CIDR. The
default security group of the VPC is replaced with an empty one so nothing can
fall back to the allow-all rule AWS creates with every VPC.

**IAM: one role, one inline policy, no managed policies.** The role can list one
bucket and read/write/delete objects inside it. `ListBucket` is a bucket-level
action so it is scoped to the bucket ARN; object actions are scoped to
`<bucket>/*`. No `s3:*`, no wildcard resources, no other service. Both instances
share it because they do the same job.

**SSE-S3, not SSE-KMS.** AES256 is free. A customer-managed KMS key is about
1 USD/month before any requests, which breaks the zero-cost rule. The trade-off
is real: no key policy, no separate audit trail, no key rotation control.

**Separate variable files, not separate directories.** dev and prod differ only in
sizing and CIDRs, so two tfvars files plus a workspace each is enough at this
size. A larger setup would split them into separate roots with a shared module.

**Instance hardening that is free.** IMDSv2 required, root volume encrypted,
detailed monitoring on. Nothing here costs extra and all three are things an audit
looks for.

## What this does not do

- **No remote state.** State lives in the local working directory and is
  gitignored. A team needs an S3 backend with locking; that is a later rung.
- **No modules.** One flat root, deliberately: modules would hide the resources
  while I am still learning them.
- **The real-AWS path is untested.** `use_localstack = false` removes the endpoint
  overrides and the dummy credentials, and then the code should talk to real AWS.
  I have not run it there, so treat it as designed, not proven. On real AWS the
  bucket name must also be globally unique, and the two instances would start
  billing.
- **Nothing is reachable.** There is no application on these instances, no load
  balancer, no DNS. This rung is infrastructure only.
- **LocalStack does not emulate EC2 behaviour.** No VM, no networking, no
  user_data. If you need to see a process run, this is not the tool.

## Tearing it down

```bash
make destroy   # terraform destroy for the current ENV
make down      # docker compose down -v, removes the container and its volume
```

`make teardown` does both. Nothing survives except the local Terraform state file
and the `.terraform` provider cache, both gitignored. `PERSISTENCE=0` in the
compose file means LocalStack keeps nothing between runs.
