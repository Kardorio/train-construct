# Construction Train

**Posez votre plan ferroviaire. Le train de chantier le construit.**

Construction Train ajoute un atelier ferroviaire et son train de chantier bidirectionnel. Il suit le réseau que vous avez planifié, dégage son passage, prolonge les voies réelles, installe les signaux et les arrêts, revient se ravitailler au dépôt et y attend une fois le chantier terminé.

Pensé pour l'extension des grands réseaux ferroviaires et des bases en blocs.

![Le train construit les rails du plan, installe les signaux puis revient au dépôt](https://raw.githubusercontent.com/Kardorio/train-construct/master/portal/gallery/construction-block-captioned-v3.gif)

## Un atelier et son train complet

Posez l'atelier sur un terrain dégagé et orientez-le avec **R avant la pose**. Il crée sa propre voie traversante et sa machine complète : **locomotive — wagon de matériaux — locomotive**. Raccordez les deux extrémités à votre réseau ferroviaire.

L'atelier possède un **stock de 100 emplacements**, accessible à la main ou avec des bras le long de son côté extérieur. Le wagon de matériaux dispose de 100 emplacements par défaut (réglage de démarrage **Taille du wagon de chantier**). Fournissez les matériaux et un carburant compatible dans l'atelier : au dépôt, il charge le wagon et le carburant des deux locomotives.

**Un seul train de chantier par planète.** Le train appartient à son atelier et travaille dans les deux sens.

## Construire en roulant

Le train circule sur les rails réels et pose le prochain rail prévu lorsque son nez actif atteint le joint de construction. Il ralentit pour travailler plutôt que de s'arrêter à chaque rail. La pince de la tête active s'anime après chaque pose réussie.

Les rails sont prioritaires. Les signaux et arrêts sont installés pendant les trajets compatibles ou lors d'un passage ultérieur. Un signal qui empêcherait le train de sortir ou de revenir est différé. Lorsque les matériaux manquent, le train retourne se ravitailler puis reprend le chantier.

## Dégager le passage

Avant de poser un rail, une rampe ou un pilier bloqué, le train dégage lui-même son emprise :

- il **pose le remblai** prévu sous la voie (le jeu le planifie automatiquement quand un plan passe sur l'eau) ;
- il **détruit les falaises** avec des explosifs pour falaises embarqués ;
- il **abat les arbres et rochers**, et retire les poissons, les objets au sol et les plantes marquées pour démolition. Le bois, la pierre et les autres produits (comme la mousse Pyanodon) vont dans le wagon, puis sont déchargés dans l'atelier au retour. Rien n'est détruit : si le wagon est plein, le train rentre le vider.

Rien de tout cela n'est réservé : vos robots peuvent toujours faire ce travail, sur le tracé comme ailleurs. Les bâtiments et véhicules restent des obstacles : le rail bloqué est mis de côté pendant que le train construit ailleurs, puis réessayé après 30 secondes, deux fois, et ensuite toutes les dix minutes. **Démarrer** relance tout de suite.

## Des robots à bord du wagon

Le wagon de matériaux possède une **grille d'équipement**, la même que celle de l'armure de puissance ; une grille qu'un autre mod donne au wagon de marchandises vanilla la remplace. Équipez-la d'une source d'énergie et de roboports personnels, emportez des robots de construction et les objets qu'il leur faut : ils construisent le reste de votre plan autour de la voie, poteaux, lampes, murs…

- À l'atelier, les matériaux de voie sont chargés en premier. Les objets constructibles du stock de l'atelier (poteaux, lampes, robots…) remplissent ensuite la place restante et restent à bord d'un voyage à l'autre. Ils ne repartent au stock que si les matériaux de voie ont besoin de la place.
- Le matériel roulant n'envoie ses robots qu'à l'arrêt. Le réglage de carte **Arrêt pour les robots du wagon tous les N rails** fait s'arrêter le train après ce nombre de rails pour attendre le retour de ses robots (une minute au plus). Plus la valeur est petite, plus le train construit en chemin, et plus le chantier est lent.
- À **0**, la valeur par défaut, le train ne s'arrête jamais pour eux : ses robots ne travaillent que pendant ses autres arrêts (signaux, déblaiement, fin du chantier).

## Voir autour du train

Comme les caravanes de Pyanodon, le train de chantier voit autour de lui : la zone qui l'entoure (environ 160 × 160 tuiles) reste visible en direct, même loin de vos radars. Suivez le chantier et pilotez le train en vue satellite partout sur le réseau.

## Choisir ce qu'il construit

Des filtres indépendants autorisent la construction :

- Des rails, au sol comme surélevés.
- Des rampes et des piliers, avec le mod Elevated Rails de Space Age.
- Des signaux ferroviaires.
- Des signaux ferroviaires chaînés.
- Des arrêts de train.
- Du remblai et des explosifs pour falaises, affichés une fois leur recherche faite.

Vos blocs utilisent seulement des rails et des signaux ordinaires ? Cochez ces deux catégories. Les catégories exclues restent disponibles pour les robots de construction. Le train peut aussi installer uniquement les signaux ou les arrêts sur un réseau existant raccordé.

Chaque catégorie possède sa propre quantité cible de chargement. La désactiver conserve sa cible et les objets déjà embarqués. Le remblai et les explosifs sont chargés jusqu'à leur cible sans retarder le départ ; s'il en manque sur le chantier, le train revient en chercher.

## Réserver le chantier ferroviaire au train

Une option de l'atelier réserve les catégories ferroviaires sélectionnées au train de chantier **sur toute la surface, pour votre force**. Elle est activée par défaut à la pose de l'atelier. Les robots déjà en route peuvent terminer leur travail.

Désactivez cette option pour rendre ces catégories aux robots. Les catégories exclues par les filtres restent toujours disponibles pour eux. Les fantômes réservés restent supprimables avec le **planificateur de déconstruction**, ses filtres compris, y compris en vue satellite.

## Carburant, déchargement et réseaux logiques

- Les carburants compatibles avec les locomotives sont acceptés, y compris ceux des mods et les qualités. La réserve cible est calculée en énergie pour chaque locomotive.
- Au quai, les locomotives déchargent leurs résidus, notamment les **cendres Pyanodon**, et le wagon ses produits de chantier (bois, pierre…). Les objets constructibles restent à bord pour les robots du wagon. Des bras peuvent les extraire de l'atelier. Si le stock est plein, le départ attend la fin du déchargement.
- Le bloc **Circuit** du panneau envoie, chacun sur le fil rouge et/ou vert de votre choix :
  - le **contenu du stock** de l'atelier, qualités comprises, synchronisé avec le réglage natif du bâtiment ;
  - les **éléments manquants** : pour chaque catégorie active, ce qui manque pour atteindre sa cible (stock et wagon comptés), plus le carburant de départ et un éventuel manque du chantier. De quoi piloter un train de ravitaillement.
- Les signaux logiques reçus ne commandent pas le train.

## Recherche et fabrication

Recherchez **Construction ferroviaire spécialisée**, après **Transport ferroviaire automatisé**.

La recette du jeu de base comprend le train et la voie interne :

- 2 locomotives, 1 wagon de marchandises et 4 coffres en acier.
- 40 plaques d'acier, 40 engrenages, 30 circuits électroniques et 15 rails.

Avec **Pyanodon Coal Processing ou Industry**, la recherche suit celle du ferroviaire automatisé du pack. La recette utilise 15 circuits ; avec **Petroleum Handling**, les 40 engrenages sont remplacés par 40 petites pièces de niveau 1. Les véhicules conservent leur coût de fabrication dans le pack installé.

## Réglages et récupération

Les plans de l'atelier mémorisent les filtres de construction, quantités cibles, réserve de carburant, réservation des robots et réglages du bloc Circuit. La copie des réglages et le clonage sont pris en charge. Un atelier reconstruit avec ces réglages attend en pause votre démarrage. Miner puis reposer un objet atelier ordinaire ne conserve pas les réglages.

Le panneau de l'atelier permet de démarrer, mettre en pause ou rappeler la machine. Pour récupérer l'ensemble, minez l'atelier ou demandez sa déconstruction par les robots. La récupération prend aussi en charge le train éloigné du dépôt et dépose les objets stockés près de leurs composants respectifs. Un occupant, un véhicule mobile ou un autre train sur la voie de l'atelier diffère cette récupération.

Avant de désinstaller, désactivez la réservation des robots ou récupérez l'atelier, puis laissez les fantômes réservés terminer leur restitution à votre force.

## Compatibilité et périmètre

**Factorio 2.1.24 ou ultérieur.** Interface française et anglaise. Aucun mod de contenu obligatoire.

Prise en charge des rails vanilla au sol et surélevés, rampes et piliers, signaux ordinaires et chaînés, arrêts, remblai, falaises, arbres et rochers, qualités, ainsi que d'une adaptation dédiée des recettes et recherches Pyanodon. Le train utilise la recherche de chemin et la signalisation natives. Le plan doit être raccordé à une voie réelle accessible ; des fantômes isolés ne sont pas un chantier atteignable.

Avant chaque rail surélevé, le train pose les piliers prévus autour de lui ; rails, rampes et piliers passent avant les signaux et arrêts. Seule l'emprise de la voie est dégagée ; les autres travaux de terrain et la construction d'autres bâtiments sont hors périmètre actuel. La cohabitation avec les trains de production demande toujours un réseau et une signalisation adaptés. La réservation d'un très grand plan déjà posé peut prendre du temps.

## Remerciements

Merci à **Rammster**, auteur du fork LTN et Pyanodon, qui a apporté une grande partie des correctifs de la version 0.7.2.
