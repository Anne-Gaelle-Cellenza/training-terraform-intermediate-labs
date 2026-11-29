# Trainer notes: secure network foundation, lab 1

Do not share this folder with learners.

## Before the session

1. Run `setup.sh` (or `setup.ps1`). It registers the resource providers and creates the shared state storage.
2. Check the VM quota and choose a size (below). **Do this days ahead**: a quota increase may not be granted, or may take time.
3. Give each learner the backend values, a unique suffix, the location and the VM size.

### Register the compute provider (if you do not use the setup script)

```bash
az provider register --namespace Microsoft.Compute --wait
```

### Check the quota

Each learner deploys 3 VMs. With a 2-core size that is **6 cores per learner**: multiply by the number of learners sharing a
subscription and region. Two limits both need enough free cores: **Total Regional vCPUs** and the **VM family** of the chosen size.

List the limits that are above zero:

```bash
az vm list-usage -l <location> --query '[?to_number(limit) > `0`].{name:localName, used:currentValue, limit:limit}' -o table
```

List the x64 sizes with 1 or 2 cores that your subscription may use in the region, with their family (bash or zsh):

```bash
az vm list-skus -l <location> --resource-type virtualMachines --all --query '[?!(restrictions[?type==`Location`])].[name, family, capabilities[?name==`vCPUs`].value | [0], capabilities[?name==`CpuArchitectureType`].value | [0], capabilities[?name==`HyperVGenerations`].value | [0]]' -o tsv | tr -d '\r' | awk -F'\t' '($3=="1" || $3=="2") && $4=="x64" && $5 ~ /V2/ {print $1, $2, $3}' | sort -k3,3n -k1,1
```

Pick a size that is in this list **and** whose family has enough quota. A listed size can have a quota of 0: on our test
subscription, the Bsv2 family did, and we used `Standard_D2als_v6` in `francecentral`. A deployment can still fail if Azure
lacks capacity; keep a second size ready.

VMs cost money while they run. Make sure every learner destroys their environment at the end.

## Checking a learner's work

### Connectivity (criterion 10)

From this folder, logged in with `az login` on the right subscription:

```bash
bash test-connectivity.sh <suffix>
```

It needs the VM names from the naming convention. It runs 7 tests through Azure Run Command. `no result` is a failure of the test
itself, not a blocked connection: check that the VM is running and has outbound access on port 443.

Limits: HTTPS from the Internet to `app` is not tested (no public IP, nothing listening). Nothing proves that SSH is listening
on the `mgmt` VM, so the blocked result `app` to `mgmt` relies on the default Ubuntu image.

The other criteria are checked by hand; there is no script for them yet.

### Rules added outside Terraform (criterion 5)

An optional check for the end of the learner's work, after the connectivity check. Add a rule that lets `mgmt` reach `data`:

```bash
az network vnet subnet show -g rg-snf-dev-<suffix> --vnet-name vnet-snf-dev-<suffix> -n snet-mgmt --query addressPrefix -o tsv
```

```bash
az network nsg rule create -g rg-snf-dev-<suffix> --nsg-name nsg-data-snf-dev-<suffix> -n TempAllowMgmt --priority 200 --direction Inbound --access Allow --protocol '*' --source-address-prefixes <mgmt-prefix> --destination-port-ranges '*'
```

Then run `terraform plan` with the learner's code and `dev` values. Expected: it proposes a change to the `data` NSG that removes
the new rule. Run `terraform apply` to remove it, then check that `plan` reports `No changes`.

**Why it matters.** In the reference solution, the rules are declared inside the NSG resource, so Terraform manages the whole
list of custom rules. With separate `azurerm_network_security_rule` resources, `plan` should **not** report the extra rule, which
does not meet the criterion. If `plan` shows nothing, remove the rule by hand:

```bash
az network nsg rule delete -g rg-snf-dev-<suffix> --nsg-name nsg-data-snf-dev-<suffix> -n TempAllowMgmt
```

**Known limit of the reference solution.** If you remove the *last* rule of an NSG from the values, Terraform may leave the rule in
Azure, because an empty list of rule blocks is treated as "not managed". Every NSG in the lab keeps at least one rule.
