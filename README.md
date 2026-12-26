# EtherShield : laboratoire de sécurité Ethereum

> Usage pédagogique uniquement, sur réseau local (Anvil). Ne jamais déployer les contrats `vulnerable/` sur un réseau public.

## Équipe
- Hamza Ben Tkhayat
- Jassem Sghaier
- Meissa Tatti

## Installation
Testé avec Foundry 1.11.0, Slither 0.11.6 et solc 0.8.28. Il faut aussi [Git](https://git-scm.com/downloads) et [Python](https://www.python.org/downloads/) 3.10 ou plus.

> Sous Windows, taper toutes les commandes dans **Git Bash** (installé avec Git), pas dans PowerShell.

**1. Foundry** (forge, anvil, cast)
```bash
curl -L https://foundry.paradigm.xyz | bash
```
Fermer puis rouvrir le terminal, ensuite :
```bash
foundryup --install 1.11.0
```

**2. Slither**, dans un environnement Python séparé

Windows (Git Bash) :
```bash
python -m venv ~/.slither-venv
source ~/.slither-venv/Scripts/activate
python -m pip install slither-analyzer==0.11.6
```
Linux / macOS :
```bash
python3 -m venv ~/.slither-venv
source ~/.slither-venv/bin/activate
python -m pip install slither-analyzer==0.11.6
```
Dans un nouveau terminal, relancer la ligne `source ...` avant d'utiliser `slither`.

**3. Le projet**
```bash
git clone https://github.com/takh-7/EtherShield.git
cd EtherShield
forge build                         # la première fois, télécharge solc 0.8.28 (Internet nécessaire)
```
Les bibliothèques (forge-std 1.9.7, OpenZeppelin 5.1.0) sont déjà incluses dans `lib/`.

**4. Vérifier**
```bash
forge --version
anvil --version
slither --version
forge test                          # 18 tests réussis
```

## Reproduire
```bash
forge build
forge test -vv                      # 18 tests avec Foundry 1.11 (les 2 invariants comptent pour 1)
forge test --match-contract Exploit # attaques sur les contrats vulnérables
forge test --match-contract Remediation
forge test --match-contract Invariant
./demo.sh Reentrancy                # avant / après pour une faille
slither . --filter-paths "lib|test|script|attackers"   # 30 résultats
```

## Déploiement local
```bash
anvil                               # terminal 1
forge script script/Deploy.s.sol --rpc-url http://127.0.0.1:8545 --broadcast \
  --private-key <une clé de test affichée par anvil>   # terminal 2
```
Le script dépose 3 ETH fictifs dans chacun des contrats `SigVault` et `Puzzle` (vulnérables et corrigés) : ils ne peuvent recevoir de l'ETH qu'à la construction.

## Démo en direct, pas à pas
Ouvrir deux terminaux dans le dossier `EtherShield`.

**Terminal 1 : lancer la blockchain locale** et la laisser tourner (`Ctrl+C` pour l'arrêter à la fin)
```bash
anvil --order fees
```

**Terminal 2 : lancer les attaques**, sur le contrat vulnérable puis sur le contrat corrigé
```bash
./demo_live.sh Reentrancy           # le coffre est vidé, puis protégé
./demo_live.sh AccessControl        # la trésorerie est détournée, puis protégée par des rôles
./demo_live.sh TxOrigin             # un faux airdrop vide le portefeuille, puis est refusé
./demo_live.sh SignatureReplay      # une signature sert 3 fois, puis une seule
./demo_live.sh DoS                  # l'enchère est bloquée, puis débloquée
./demo_live.sh FrontRunning         # Mallory paie plus et passe avant Alice
./demo.sh FrontRunning              # la correction du front-running (test Forge, sans Anvil)
```
Pour tout lancer à la suite (environ 30 secondes) : `./demo_live.sh All`

Exemple de résultat :
```text
=== Reentrancy: 1) BEFORE FIX (VulnerableVault) ===
Alice deposited 10 ETH. Mallory attacks with 1 ETH...
Attack: accepted | vault: 0 ETH | attacker contract: 11 ETH

=== Reentrancy: 2) AFTER FIX (FixedVault) ===
Same attack: REFUSED (transfer failed) | vault: 10 ETH | attacker contract: 0 ETH
```

**Pour finir : les tests et l'audit**
```bash
forge test
slither . --filter-paths "lib|test|script|attackers"
```

Chaque démonstration déploie ses propres contrats : on peut la relancer sans redémarrer Anvil. Elle s'arrête avec `UNEXPECTED RESULT` si le résultat n'est pas celui attendu.

## Structure
| Dossier | Contenu |
|---|---|
| `src/vulnerable` | 6 contrats volontairement vulnérables |
| `src/fixed` | 6 versions corrigées |
| `src/attackers` | contrats attaquants du laboratoire |
| `test` | exploits, non-régression, fuzzing, invariants |
| `script` | déploiement local |
| `audit` | rapport d'audit, sorties Slither et résultats des tests |

Un test `test_Exploit_*` réussi signifie que la faille est reproduite ; un test `test_Fixed_*` réussi signifie qu'elle est bloquée.
