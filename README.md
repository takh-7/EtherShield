# EtherShield : laboratoire de sécurité Ethereum

> Usage pédagogique uniquement, sur réseau local (Anvil). Ne jamais déployer les contrats `vulnerable/` sur un réseau public.

## Équipe
- Hamza Ben Tkhayat
- Jassem Sghaier
- Meissa Tatti

## Prérequis
Foundry (forge, anvil, cast), Python 3 et `pip install slither-analyzer`.
Installation de Foundry : voir https://book.getfoundry.sh
Versions testées : Foundry 1.11.0, Slither 0.11.6.
Sous Windows, lancer les scripts `.sh` et les commandes ci-dessous dans Git Bash (pas dans PowerShell).
Les bibliothèques (forge-std 1.9.7, OpenZeppelin 5.1.0) sont incluses dans `lib/`. Compilateur : solc 0.8.28.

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

## Démonstrations en direct sur Anvil
```bash
anvil --order fees                  # terminal 1
./demo_live.sh Reentrancy           # terminal 2 : attaque du contrat vulnérable, puis du contrat corrigé
./demo_live.sh                      # sans nom : front-running
./demo_live.sh All                  # les six à la suite
```
Noms possibles : `Reentrancy`, `AccessControl`, `TxOrigin`, `SignatureReplay`, `FrontRunning`, `DoS`.
Chaque démonstration déploie ses propres contrats et s'arrête si le résultat n'est pas celui attendu. `FrontRunning` montre seulement l'attaque ; la version corrigée se teste avec `./demo.sh FrontRunning`.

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

## Git
```bash
git clone https://github.com/takh-7/EtherShield.git
cd EtherShield
```
