# Challenge: secure network foundation, lab 1

- [Challenge: secure network foundation, lab 1](#challenge-secure-network-foundation-lab-1)
  - [Scenario](#scenario)
  - [Rules](#rules)
  - [Suggested way of working](#suggested-way-of-working)
  - [What the trainer gives you](#what-the-trainer-gives-you)
  - [The architecture](#the-architecture)
  - [Conventions](#conventions)
  - [Requirements](#requirements)
    - [Environments](#environments)
    - [Network](#network)
    - [Storage](#storage)
    - [Test machines (last step)](#test-machines-last-step)
    - [Outputs](#outputs)
  - [Acceptance criteria](#acceptance-criteria)

Suggested time: 2 to 2.5 hours.

## Scenario

A client is starting a data platform on Azure. Before any application is deployed, they need a secure network foundation: a segmented
network, and storage for data and logs. They want the same code to build a **dev** and a **prod** environment, and they want
Terraform to be the only way anything is created, so the code and the real infrastructure never disagree. Before accepting the work,
they want proof that the network rules behave as intended.

You are the engineer. Build that secure network foundation.

## Rules

- There is no step-by-step guide. You have the schema, the requirements and the acceptance criteria. Use the documentation freely.
- Create and change resources **only through Terraform**. You may use the Azure CLI or the portal to **look** at what exists, never to change it.
- Use any provider and any Terraform feature you like, as long as the acceptance criteria pass.
- Deploy **dev** only. For **prod** you only run `plan`; nothing is applied there.
- Do not put secrets or subscription IDs in the code.

## Suggested way of working

These are guidelines, not instructions: questions to ask yourself, in roughly this order.

1. Think about which Terraform version to use.
2. Think about which providers you need, and which version of each.
3. Create the basic files: `version.tf` and `providers.tf`.
4. Create the backend configuration.
5. Run `terraform init`.
6. Decide whether you need modules, and where loops would help.
7. Create the `.tf` files the architecture requires.
8. Check your work against the acceptance criteria as you go, and fix what fails.

## What the trainer gives you

- A first resource group on which you have the `Contributor` role and `Storage Blob Data Contributor`. This resource group holds the storage account and container for the backend (**warning**! The same storage account and container are shared by all participants in the lab! Make your personal state file names distinct, for example by adding your initials/three-letter code...).
- A second resource group `rg-snf-<env>-<suffix>` on which you have the `Contributor` role. This resource group holds the resources you will create for the lab (secure network foundation).
- Your **suffix** (2 to 4 lowercase letters, for example your initials or three-letter code). It distinguishes your resources from those of the other participants.
- The location to use.
- The VM size to use.

No deployment to **prod** is planned. If that changes, the trainer will provide a suitable resource group for the deployment!

## The architecture

![Lab 1 schema](schema-lab1.png)

For each environment (`dev`, `prod`), one resource group contains:

- a virtual network with three subnets, each protected by a network security group defining the allowed flows between subnets;
- two storage accounts, `data` and `logs`, that will hold the customer data to store.

This matches the secure network architecture we want to build.  
In addition, and to test the infrastructure, the `dev` environment gets one Linux test machine in each subnet. These machines are used during the test phases to send traffic from one subnet to another and check that allowed and forbidden access behaves as expected.

Terraform state is stored remotely, in the shared storage account provided for this purpose.

## Conventions

**Names** (lowercase, using the project `snf` for "secure network foundation", the environment and your suffix):

| Resource | Pattern | Example |
|---|---|---|
| Resource group | `rg-snf-<env>-<suffix>` | `rg-snf-dev-nm` |
| Virtual network | `vnet-snf-<env>-<suffix>` | `vnet-snf-dev-nm` |
| Subnet | `snet-<role>` | `snet-app` |
| Network security group | `nsg-<role>-snf-<env>-<suffix>` | `nsg-app-snf-dev-nm` |
| Storage account | `stsnf<role><env><suffix>` | `stsnfdatadevnm` |
| Network interface | `nic-<role>-snf-<env>-<suffix>` | `nic-app-snf-dev-nm` |
| Virtual machine | `vm-<role>-snf-<env>-<suffix>` | `vm-app-snf-dev-nm` |

**Tags**, on every resource that supports them:

| Tag | Value |
|---|---|
| `environment` | `dev` or `prod` |
| `project` | `snf` |
| `owner` | your suffix |
| `managed-by` | `terraform` |

## Requirements

### Environments

- `dev` and `prod` use **the same code**. They differ only in the values you pass in.
- State for `dev` and `prod` is kept in separate state files, and your state file names include your suffix.
- Authentication to Azure uses your CLI login, and the subscription comes from the environment, not from the code.

### Network

- One virtual network per environment, with an address space you choose.
- Three subnets: `app`, `data`, `mgmt`.
- One network security group per subnet, associated with it.
- Subnets and their address prefixes, and the security rules of each NSG, are **data**: adding a subnet or a rule must not require touching the code.
- The inbound rules to implement:

| Subnet | Required behaviour |
|---|---|
| `app` | allows TCP 443 from the Internet, and accepts SSH (TCP 22) from the `mgmt` subnet **only** |
| `data` | accepts traffic from the `app` subnet **only** |
| `mgmt` | accepts **no** traffic from the virtual network |

These describe how the network must behave, not just which rules must exist.

- A rule that someone adds to one of these network security groups outside Terraform must show up in `terraform plan`.

### Storage

- Two storage accounts per environment: `data` and `logs`.
- They are built by **one reusable module**, used twice: two `module` blocks, or one block that creates two instances.
- Both accounts:
  - accept only HTTPS and TLS 1.2 or higher;
  - allow no anonymous (public) access to blobs;
  - keep deleted blobs and deleted containers recoverable for 7 days.
- Replication differs by environment: locally redundant in `dev`, zone redundant in `prod`.

### Test machines (last step)

Do this once the rest of the infrastructure works. The machines are there to prove that your network rules behave as intended.

- In `dev`, one Linux virtual machine in each of the `app`, `data` and `mgmt` subnets, each with its own network interface.
- All three use the size the trainer gives you.
- No public IP addresses.
- No password or private key written in the code or the values files.
- Which subnets get a machine is **input data**: `prod` gets no test machines, and adding a subnet must not force you to add a machine.

To test from inside a machine, you can use `az vm run-command invoke`. Use it only to run connectivity checks, not to configure the machine.

### Outputs

The root configuration exposes these outputs:

| Output | Content |
|---|---|
| `resource_group_name` | name of the resource group |
| `vnet_id` | ID of the virtual network |
| `subnet_ids` | map of subnet name (for example `snet-app`) to subnet ID |
| `storage_account_names` | map of `data` and `logs` to the account names |

## Acceptance criteria

Your work is complete when **all** of the following are true. The trainer checks them.

1. **Clean code.** `terraform fmt -check` and `terraform validate` pass. The Terraform version and every provider have a version constraint.
2. **Idempotent.** After `terraform apply` on `dev`, an immediate `terraform plan` reports `No changes`.
3. **State matches reality.** Every resource that exists in the `dev` resource group is tracked in the Terraform state. Nothing was created outside Terraform, and nothing is hidden inside another resource. The one exception is a VM's OS disk, which counts as tracked through its VM.
4. **Naming and tags.** All names follow the conventions above, and all required tags are present on every resource that supports them. VM OS disks are excluded from the naming and tag checks.
5. **Network is data-driven.** The `dev` virtual network has the three subnets, each with its NSG associated. Adding a subnet or a rule only requires changing the values you pass in. A rule added to one of these network security groups outside Terraform shows up in `terraform plan`.
6. **Storage module.** Both storage accounts come from one module used twice, and they meet every storage requirement above.
7. **Same code, two environments.** A `terraform plan` for `prod` succeeds with the same code, and shows the production differences: zone-redundant storage and no test machines. Nothing is applied to `prod`.
8. **No secrets in code.** The code contains no secrets or subscription IDs, and the backend configuration is supplied from outside the code.
9. **Outputs.** All four outputs exist and return the expected values.
10. **Connectivity.** Between the `dev` test machines:

    | From → to | Test | Expected |
    |---|---|---|
    | `app` → `data` | ping and TCP 22 | works |
    | `mgmt` → `data` | ping and TCP 22 | blocked |
    | `mgmt` → `app` | TCP 22 | works |
    | `data` → `app` | TCP 22 | blocked |
    | `app` → `mgmt` | TCP 22 | blocked |

11. **Clean destroy.** `terraform destroy` on `dev` removes the resource group and everything in it. Do this last.

When you have met criteria 1 to 10, tell the trainer. Keep `dev` running until the trainer has checked it.
