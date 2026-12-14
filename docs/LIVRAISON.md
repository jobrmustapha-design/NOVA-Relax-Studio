# NOVA Relax Studio V3 Pro — Livraison

Document interne de livraison (Agent 12 — GitHub/livraison).
Version livrée : **3.0.0+3** · applicationId : `com.elaprint.novarelax`

## Dépôt cible

- **Dépôt :** https://github.com/jobrmustapha-design/NOVA-Relax-Studio
- **Branche :** `main` (branche par défaut, celle que la CI écoute)
- **Remote attendu :** `git@github.com:jobrmustapha-design/NOVA-Relax-Studio.git`
  (SSH, via deploy key — voir procédure ci-dessous) ou l'URL HTTPS équivalente.
- L'initialisation Git, le commit et le push sont faits par l'**Agent 1**,
  pas par l'Agent 12.

## Checklist de livraison

### Code & qualité (Agents 1/10/11)
- [ ] Les 12 expériences sont présentes et distinctes (mécanique tactile réelle chacune)
- [ ] `flutter pub get` OK
- [ ] `flutter analyze` : 0 erreur (warnings traités ou justifiés)
- [ ] `flutter test` : tous les tests verts
- [ ] `flutter build apk --debug` OK, APK installé et testé sur appareil réel
- [ ] `flutter build apk --release` OK (signature debug par défaut — voir ci-dessous)
- [ ] Rapport de tests joint à la livraison (commandes, résultats, appareil testé)
- [ ] Captures d'écran réelles inspectées (accueil, expériences, réglages, EN/FR/AR + RTL)

### Contenu & conformité
- [ ] Langues EN/FR/AR complètes, aucun texte UI codé en dur hors `lib/core/l10n.dart`
- [ ] 100 % offline : aucune permission, aucun appel réseau, aucun SDK pub/analytics
- [ ] Monétisation **non branchée** (pas d'AdMob, pas d'achat intégré) — annoncé honnêtement
- [ ] Aucun asset externe : sons synthétisés originaux (`tools/generate_sounds.py`)
- [ ] Aucune marque/logo/ressource propriétaire d'un tiers

### Dépôt GitHub
- [ ] `README.md` à jour (présentation, commandes, structure, notes publication)
- [ ] `.gitignore` en place **avant** le premier commit (secrets exclus dès le départ)
- [ ] `pubspec.lock` commité volontairement (application → builds reproductibles, CI incluse)
- [ ] `.github/workflows/build.yml` présent ; premier run CI vert sur `main`
      (analyze + test + APK debug/release en artifacts téléchargeables)
- [ ] Aucun secret dans l'historique (voir section Sécurité)
- [ ] ZIP final de livraison généré si demandé, hors dépôt ou en release GitHub

## Sécurité — aucun secret, jamais

Ne doivent **jamais** entrer dans le dépôt (déjà couverts par `.gitignore`) :

- `*.keystore`, `*.jks`, `key.properties` (signature Android)
- `.env*`, clés API, tokens, mots de passe
- `google-services.json`, fichiers de compte de service, clés privées SSH

Avant le premier push, vérifier ce qui part réellement :

```bash
git status --short          # relire chaque fichier ajouté
git ls-files | grep -Ei 'keystore|key\.properties|\.env|secret|credential'   # doit ne rien renvoyer
```

Si un secret a été commité par erreur : le considérer comme compromis
(le révoquer/régénérer), pas seulement le retirer du commit suivant.

## Signature release — état honnête

Le dépôt ne contient ni keystore ni `key.properties`. Le template Flutter
standard signe donc `flutter build apk --release` avec la **clé debug** :
parfait pour tester/partager un APK, **refusé par Google Play**.

Pour publier (étape séparée, hors V3) : créer un keystore d'upload personnel,
le conserver hors dépôt (sauvegarde chiffrée), créer `android/key.properties`
localement (git-ignoré) ou injecter les valeurs via les secrets GitHub
Actions dans un workflow de release dédié, et activer Play App Signing.

## Procédure deploy key (si le push est refusé)

Symptôme typique : `Permission denied (publickey)` ou push rejeté faute
d'accès en écriture au dépôt. Solution : une **deploy key** dédiée à ce
dépôt (même principe que celle déjà utilisée pour StockFripe).

1. **Générer une paire de clés dédiée** sur la machine qui pousse
   (ne jamais réutiliser une clé personnelle, ne jamais partager la privée) :

   ```bash
   ssh-keygen -t ed25519 -C "nova-relax-studio-deploy" -f ~/.ssh/nova_relax_studio_deploy
   ```

2. **Ajouter la clé publique sur GitHub** (par Mustapha, propriétaire du dépôt) :
   dépôt → *Settings* → *Deploy keys* → *Add deploy key* →
   titre `nova-relax-studio-deploy`, coller le contenu de
   `~/.ssh/nova_relax_studio_deploy.pub`, cocher **Allow write access**.

3. **Configurer SSH** pour utiliser cette clé sur github.com
   (dans `~/.ssh/config`, hors dépôt) :

   ```
   Host github.com
     HostName github.com
     User git
     IdentityFile ~/.ssh/nova_relax_studio_deploy
     IdentitiesOnly yes
   ```

   Si plusieurs deploy keys coexistent (ex. StockFripe + NOVA), utiliser un
   alias d'hôte distinct par dépôt, par ex. `Host github-nova`, et un remote
   `git@github-nova:jobrmustapha-design/NOVA-Relax-Studio.git`.

4. **Vérifier l'accès** puis pousser :

   ```bash
   ssh -T git@github.com        # doit saluer le dépôt jobrmustapha-design/NOVA-Relax-Studio
   git remote -v                # remote SSH, pas HTTPS
   git push -u origin main
   ```

5. **Après le push :** vérifier sur GitHub que le run CI
   « Build NOVA Relax Studio » démarre et passe au vert, et que les APK
   sont téléchargeables dans les artifacts du run.

Règles : la clé privée ne quitte jamais la machine, n'est jamais collée dans
le chat ni commitée ; en cas de doute, la révoquer dans *Settings → Deploy
keys* et en régénérer une.

## Après livraison (hors périmètre V3, pour mémoire)

- Compte Google Play Developer, fiche store EN/FR/AR, captures, icône 512 px
- Politique de confidentialité (URL publique) + déclaration Data safety
  (attendu : aucune donnée collectée)
- Keystore d'upload + Play App Signing, build `.aab` signé
- Test fermé si le compte l'exige (testeurs + durée selon les règles Google)
- Monétisation éventuelle (AdMob/premium) : chantier séparé, avec consentement
  et déclarations associées — rien n'est branché en V3
