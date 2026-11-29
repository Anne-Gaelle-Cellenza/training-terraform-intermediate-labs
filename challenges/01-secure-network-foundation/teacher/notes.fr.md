# Notes du formateur : socle réseau sécurisé, lab 1

Ne partagez pas ce dossier avec les participants.

## Avant la session

1. Exécutez `setup.sh` (ou `setup.ps1`). Le script enregistre les fournisseurs de ressources et crée le stockage partagé du state.
2. Vérifiez les quotas de VM et choisissez une taille (voir ci-dessous). **Faites-le plusieurs jours à l'avance** : une augmentation de quota peut être refusée ou prendre du temps.
3. Donnez à chaque participant les valeurs du backend, un suffixe unique, la région et la taille de VM.

Les messages affichés par les scripts sont en anglais.

### Enregistrer le fournisseur Compute (si vous n'utilisez pas le script de préparation)

```bash
az provider register --namespace Microsoft.Compute --wait
```

### Vérifier les quotas

Chaque participant déploie 3 VM. Avec une taille à 2 cœurs, cela fait **6 cœurs par participant** : multipliez par le nombre de
participants qui partagent un même abonnement et une même région. Deux limites doivent avoir assez de cœurs disponibles :
**Total Regional vCPUs** et la **famille de VM** de la taille choisie.

Lister les limites supérieures à zéro :

```bash
az vm list-usage -l <location> --query '[?to_number(limit) > `0`].{name:localName, used:currentValue, limit:limit}' -o table
```

Lister les tailles x64 à 1 ou 2 cœurs que votre abonnement peut utiliser dans la région, avec leur famille (bash ou zsh) :

```bash
az vm list-skus -l <location> --resource-type virtualMachines --all --query '[?!(restrictions[?type==`Location`])].[name, family, capabilities[?name==`vCPUs`].value | [0], capabilities[?name==`CpuArchitectureType`].value | [0], capabilities[?name==`HyperVGenerations`].value | [0]]' -o tsv | tr -d '\r' | awk -F'\t' '($3=="1" || $3=="2") && $4=="x64" && $5 ~ /V2/ {print $1, $2, $3}' | sort -k3,3n -k1,1
```

Choisissez une taille présente dans cette liste **et** dont la famille a un quota suffisant. Une taille listée peut avoir un quota
de 0 : c'était le cas de la famille Bsv2 sur notre abonnement de test, et nous avons utilisé `Standard_D2als_v6` dans
`francecentral`. Un déploiement peut tout de même échouer si Azure manque de capacité ; prévoyez une seconde taille.

Les VM sont facturées tant qu'elles fonctionnent. Assurez-vous que chaque participant détruit son environnement à la fin.

## Vérifier le travail d'un participant

### Connectivité (critère 10)

Depuis ce dossier, après vous être connecté avec `az login` sur le bon abonnement :

```bash
bash test-connectivity.sh <suffix>
```

Le script s'appuie sur les noms de VM définis par la convention de nommage. Il exécute 7 tests avec Azure Run Command. Le résultat
`no result` signale un échec du test lui-même, et non une connexion bloquée : vérifiez que la VM est démarrée et qu'elle dispose
d'un accès sortant sur le port 443.

Limites : le HTTPS depuis Internet vers `app` n'est pas testé (aucune IP publique, aucun service à l'écoute). Rien ne prouve que le
SSH est à l'écoute sur la VM `mgmt` : le résultat « bloqué » de `app` vers `mgmt` repose donc sur la configuration par défaut de
l'image Ubuntu.

Les autres critères se vérifient à la main ; il n'existe pas encore de script pour eux.

### Règles ajoutées en dehors de Terraform (critère 5)

Vérification facultative, à la fin du travail du participant et après le test de connectivité. Ajoutez une règle qui permet à `mgmt` d'atteindre `data` :

```bash
az network vnet subnet show -g rg-snf-dev-<suffix> --vnet-name vnet-snf-dev-<suffix> -n snet-mgmt --query addressPrefix -o tsv
```

```bash
az network nsg rule create -g rg-snf-dev-<suffix> --nsg-name nsg-data-snf-dev-<suffix> -n TempAllowMgmt --priority 200 --direction Inbound --access Allow --protocol '*' --source-address-prefixes <mgmt-prefix> --destination-port-ranges '*'
```

Lancez ensuite `terraform plan` avec le code du participant et les valeurs de `dev`. Résultat attendu : il propose une
modification du NSG `data` qui supprime la nouvelle règle. Lancez `terraform apply` pour la supprimer, puis vérifiez que `plan`
affiche `No changes`.

**Pourquoi c'est important.** Dans la solution de référence, les règles sont déclarées à l'intérieur de la ressource NSG :
Terraform gère donc l'ensemble des règles personnalisées. Avec des ressources `azurerm_network_security_rule` séparées, `plan` ne
devrait **pas** signaler la règle ajoutée, ce qui ne remplit pas le critère. Si `plan` n'affiche rien, supprimez la règle à la
main :

```bash
az network nsg rule delete -g rg-snf-dev-<suffix> --nsg-name nsg-data-snf-dev-<suffix> -n TempAllowMgmt
```

**Limite connue de la solution de référence.** Si vous retirez des valeurs la *dernière* règle d'un NSG, Terraform risque de la
laisser dans Azure, car une liste vide de blocs de règles est considérée comme « non gérée ». Chaque NSG du lab conserve au moins
une règle.
