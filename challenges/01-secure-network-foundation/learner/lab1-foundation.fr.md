# Lab 1, socle réseau sécurisé

- [Lab 1, socle réseau sécurisé](#lab-1-socle-réseau-sécurisé)
  - [Contexte](#contexte)
  - [Règles](#règles)
  - [Démarche suggérée](#démarche-suggérée)
  - [Ce que le formateur vous fournit](#ce-que-le-formateur-vous-fournit)
  - [Architecture](#architecture)
  - [Conventions](#conventions)
  - [Exigences](#exigences)
    - [Environnements](#environnements)
    - [Réseau](#réseau)
    - [Stockage](#stockage)
    - [Machines de test (dernière étape)](#machines-de-test-dernière-étape)
    - [Outputs](#outputs)
  - [Critères de validation](#critères-de-validation)

Durée conseillée : 2 h à 2 h 30.

## Contexte

Un client lance une plateforme de données sur Azure. Avant tout déploiement applicatif, il a besoin d'un socle réseau sécurisé : un
réseau segmenté et du stockage pour les données et les journaux. Il veut que le même code permette de construire un environnement de
**dev** et un environnement de **prod**, et que Terraform soit le seul moyen de créer des ressources, afin que le code et
l'infrastructure réelle ne divergent jamais. Avant de valider le travail, il veut la preuve que les règles réseau se comportent comme
prévu.

Vous êtes l'ingénieur en charge. À vous de construire ce socle réseau sécurisé.

## Règles

- Il n'y a pas de guide pas à pas. Vous disposez du schéma, des exigences et des critères de validation. Utilisez librement la documentation.
- Créez et modifiez les ressources **uniquement avec Terraform**. Vous pouvez utiliser Azure CLI ou le portail pour **consulter** ce qui existe, jamais pour le modifier.
- Utilisez les providers et les fonctionnalités Terraform de votre choix, tant que les critères de validation sont respectés.
- Déployez **uniquement dev**. Pour **prod**, vous exécutez seulement `plan` ; rien n'y est appliqué.
- Ne mettez ni secret ni ID d'abonnement dans le code.

## Démarche suggérée

Ce sont des pistes, pas des instructions : des questions à vous poser, à peu près dans cet ordre.

1. Réfléchissez à la version de Terraform à utiliser.
2. Réfléchissez à l'ensemble des providers à utiliser et à leur version.
3. Créez les fichiers de base : `version.tf` et `providers.tf`.
4. Créez la configuration du backend.
5. Lancez un `terraform init`.
6. Réfléchissez, si besoin, à la création de modules ou à l'usage de boucles.
7. Créez les fichiers `.tf` requis par l'architecture.
8. Vérifiez au fur et à mesure votre travail par rapport aux critères de validation, et corrigez ce qui ne passe pas.

## Ce que le formateur vous fournit

- Un premier groupe de ressources sur lequel vous êtes contributeurs (`Contributor`) ainsi que `Storage Blob Data Contributor` ; ce groupe de ressources portera le compte de stockage et containeur pour le backend (**attention** ! Le même compte de stockage + containeur est partagé par tous les participants du lab ! Songez à différentier le nom de vos fichiers d'état _personnel_ par exemple en ajoutant le trigramme/suffixe vous correspondant...).
- Un deuxième groupe de resources `rg-snf-<env>-<suffix>` sur lequel vous êtes contributeurs (`Contributor`) ; ce groupe de ressources portera les ressources quevous serez amenés à créer pour le lab (socle réseau sécurisé).
- Votre **suffixe** (2 à 4 lettres minuscules, par exemple vos initiales/trigramme). Il distingue vos ressources de celles des autres participants.
- La région à utiliser.
- La taille de VM à utiliser.

Il n'y aura, a priori, pas de déploiment en **prod**. Si cela devait changer, le formateur vous fournira un groupe de ressources adéquat pour le déploiement !

## Architecture

![Schéma du lab 1](schema-lab1.fr.png)

Pour chaque environnement (`dev`, `prod`), un groupe de ressources contient :

- un réseau virtuel avec trois sous-réseaux, chacun protégé par un groupe de sécurité réseau (NSG) définissant les flux autorisés entre chaque sous-réseau ;
- deux comptes de stockage, `data` et `logs` qui porteront les données clients à stocker.

Ceci correspond à l'architecture réseau sécurisée que l'on souhaite mettre en place.  
De manière additionnelle, et dans un but de test de l'infra mise en place, l'environnement de `dev` reçoit une machine de test Linux dans chaque sous-réseau. Ces machines seront mises à contribution lors des phases de tests, pour envoyer des flux d'un sous-réseau à un autre et vérifier les accès autorisés / interdits.  

Le state Terraform est stocké à distance, dans le compte de stockage partagé prévu à cet effet.

## Conventions

**Noms** (en minuscules, avec le code projet `snf` pour « secure network foundation », l'environnement et votre suffixe) :

| Ressource | Modèle | Exemple |
|---|---|---|
| Groupe de ressources | `rg-snf-<env>-<suffix>` | `rg-snf-dev-nm` |
| Réseau virtuel | `vnet-snf-<env>-<suffix>` | `vnet-snf-dev-nm` |
| Sous-réseau | `snet-<role>` | `snet-app` |
| Groupe de sécurité réseau | `nsg-<role>-snf-<env>-<suffix>` | `nsg-app-snf-dev-nm` |
| Compte de stockage | `stsnf<role><env><suffix>` | `stsnfdatadevnm` |
| Interface réseau | `nic-<role>-snf-<env>-<suffix>` | `nic-app-snf-dev-nm` |
| Machine virtuelle | `vm-<role>-snf-<env>-<suffix>` | `vm-app-snf-dev-nm` |

**Tags**, sur toutes les ressources qui les prennent en charge :

| Tag | Valeur |
|---|---|
| `environment` | `dev` ou `prod` |
| `project` | `snf` |
| `owner` | votre suffixe |
| `managed-by` | `terraform` |

## Exigences

### Environnements

- `dev` et `prod` utilisent **le même code**. Seules les valeurs fournies en entrée diffèrent.
- Les states de `dev` et de `prod` sont conservés dans des fichiers distincts, et le nom de vos fichiers de state contient votre suffixe.
- L'authentification à Azure utilise votre connexion Azure CLI, et l'abonnement vient de l'environnement d'exécution, pas du code.

### Réseau

- Un réseau virtuel par environnement, avec la plage d'adresses de votre choix.
- Trois sous-réseaux : `app`, `data`, `mgmt`.
- Un groupe de sécurité réseau par sous-réseau, associé à celui-ci.
- Les sous-réseaux, leurs préfixes d'adresses et les règles de sécurité de chaque NSG sont des **données** : ajouter un sous-réseau ou une règle ne doit pas demander de modifier le code.
- Les règles entrantes à mettre en place :

| Sous-réseau | Comportement attendu |
|---|---|
| `app` | autorise TCP 443 depuis Internet, et accepte le SSH (TCP 22) depuis le sous-réseau `mgmt` **uniquement** |
| `data` | accepte le trafic depuis le sous-réseau `app` **uniquement** |
| `mgmt` | n'accepte **aucun** trafic provenant du réseau virtuel |

Ce tableau décrit le comportement attendu du réseau, et pas seulement les règles qui doivent exister.

- Une règle ajoutée en dehors de Terraform à l'un de ces groupes de sécurité réseau doit apparaître dans `terraform plan`.

### Stockage

- Deux comptes de stockage par environnement : `data` et `logs`.
- Ils sont construits par **un seul module réutilisable**, utilisé deux fois : deux blocs `module`, ou un bloc qui crée deux instances.
- Les deux comptes :
  - n'acceptent que HTTPS, avec TLS 1.2 ou supérieur ;
  - n'autorisent aucun accès anonyme (public) aux blobs ;
  - permettent de récupérer pendant 7 jours les blobs et les conteneurs supprimés.
- La réplication dépend de l'environnement : redondance locale (LRS) en `dev`, redondance entre zones (ZRS) en `prod`.

### Machines de test (dernière étape)

Faites cette étape une fois que le reste de l'infrastructure fonctionne. Ces machines servent à prouver que vos règles réseau se comportent comme prévu.

- En `dev`, une machine virtuelle Linux dans chacun des sous-réseaux `app`, `data` et `mgmt`, chacune avec sa propre interface réseau.
- Les trois utilisent la taille fournie par le formateur.
- Aucune adresse IP publique.
- Aucun mot de passe ni aucune clé privée écrits dans le code ou dans les fichiers de valeurs.
- La liste des sous-réseaux qui reçoivent une machine est une **donnée d'entrée** : `prod` n'a aucune machine de test, et ajouter un sous-réseau ne doit pas obliger à ajouter une machine.

Pour tester depuis une machine, vous pouvez utiliser `az vm run-command invoke`. Utilisez cette commande uniquement pour des tests de connectivité, pas pour configurer la machine.

### Outputs

La configuration racine expose les outputs suivants :

| Output | Contenu |
|---|---|
| `resource_group_name` | nom du groupe de ressources |
| `vnet_id` | ID du réseau virtuel |
| `subnet_ids` | map associant le nom de chaque sous-réseau (par exemple `snet-app`) à son ID |
| `storage_account_names` | map associant `data` et `logs` aux noms des comptes |

## Critères de validation

Votre travail est terminé lorsque **tous** les points suivants sont vrais. Le formateur les vérifie.

1. **Code propre.** `terraform fmt -check` et `terraform validate` réussissent. La version de Terraform et celle de chaque provider sont contraintes.
2. **Idempotence.** Après un `terraform apply` sur `dev`, un `terraform plan` lancé immédiatement affiche `No changes`.
3. **Le state correspond à la réalité.** Chaque ressource présente dans le groupe de ressources `dev` est suivie dans le state Terraform. Rien n'a été créé en dehors de Terraform, et rien n'est caché à l'intérieur d'une autre ressource. La seule exception est le disque système d'une VM, considéré comme suivi par l'intermédiaire de sa VM.
4. **Noms et tags.** Tous les noms respectent les conventions ci-dessus, et tous les tags requis sont présents sur toutes les ressources qui les prennent en charge. Les disques système des VM sont exclus du contrôle des noms et des tags.
5. **Réseau piloté par les données.** Le réseau virtuel `dev` contient les trois sous-réseaux, chacun associé à son NSG. Ajouter un sous-réseau ou une règle demande seulement de modifier les valeurs fournies en entrée. Une règle ajoutée en dehors de Terraform à l'un de ces groupes de sécurité réseau apparaît dans `terraform plan`.
6. **Module de stockage.** Les deux comptes de stockage proviennent d'un même module utilisé deux fois, et respectent toutes les exigences de stockage ci-dessus.
7. **Même code, deux environnements.** Un `terraform plan` pour `prod` réussit avec le même code et montre les différences propres à la production : stockage redondant entre zones et aucune machine de test. Rien n'est appliqué sur `prod`.
8. **Aucun secret dans le code.** Le code ne contient ni secret ni ID d'abonnement, et la configuration du backend est fournie depuis l'extérieur du code.
9. **Outputs.** Les quatre outputs existent et renvoient les valeurs attendues.
10. **Connectivité.** Entre les machines de test de `dev` :

    | Source → destination | Test | Résultat attendu |
    |---|---|---|
    | `app` → `data` | ping et TCP 22 | fonctionne |
    | `mgmt` → `data` | ping et TCP 22 | bloqué |
    | `mgmt` → `app` | TCP 22 | fonctionne |
    | `data` → `app` | TCP 22 | bloqué |
    | `app` → `mgmt` | TCP 22 | bloqué |

11. **Destruction propre.** `terraform destroy` sur `dev` supprime le groupe de ressources et tout son contenu. Faites-le en dernier.

Lorsque les critères 1 à 10 sont remplis, prévenez le formateur. Laissez `dev` en place jusqu'à ce qu'il ait vérifié votre travail.
