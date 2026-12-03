# R305 Progsys – Projet 2026-2027

![img](readme/mandelbrot.png)

## Ensemble de Mandelbrot

Considérons la suite définie par \(u_{n+1} = u_n^2 + c\), où \(u_0 = 0\) et où \(c\) est une valeur choisie.

Selon les différentes valeurs de \(c\), la suite peut soit converger vers un point, soit diverger.

La question est de savoir quelles valeurs de \(c\) permettent à la suite de rester inférieure à une certaine valeur, ainsi que le nombre d'itérations nécessaires pour le vérifier.

| c | u₀ | u₁ | u₂ | u₃ | uₙ < 2 | n |
|---|---|---|---|---|---|---|
| 1/10 | 0 | 1/10 | 11/100 | 1121/10000 | oui | max (3) |
| 1/5 | 0 | 1/5 | 6/25 | 161/625 | oui | max (3) |
| 1 | 0 | 1 | 2 | 5 | non | 2 |
| 10 | 0 | 10 | 110 | 12110 | non | 1 |

Dans ce tableau, nous étudions les valeurs c = 1/10, c = 1/5, c = 1 et c = 10. Après le nombre maximal d'itérations (ici 3), les suites correspondant à c = 1/10 et c = 1/5 restent inférieures à 2. En revanche, pour c = 1 et c = 10, le résultat dépasse 2 après respectivement 2 et 1 itérations.

La constante c est choisie parmi les nombres complexes, que nous pouvons associer aux pixels d'un écran. Ces pixels peuvent être colorés afin d'indiquer le nombre d'itérations nécessaires pour effectuer cette vérification.

### Code source fourni

Le code source fourni est un visualiseur fonctionnel de l'ensemble de Mandelbrot, qui permet d'explorer l'ensemble à l'aide de la souris et du clavier. L'interface utilisateur est développée avec Ebiten.

- Touches directionnelles + I + J : déplacement + zoom avant + zoom arrière
- Molette de la souris : zoom avant/arrière autour du pointeur de la souris
- Touches de 0 à 9 : préréglages

# Partie A

Dans cette partie, nous allons paralléliser le calcul de l'ensemble de Mandelbrot.

La couleur de chaque pixel d'une visualisation de l'ensemble de Mandelbrot peut être calculée de manière concurrente.

Les fonctions utilisées pour cela sont :

- `renderPixel` définit les valeurs RGBA de chaque pixel.
- `renderFrame` appelle `renderPixel` pour tous les pixels et renvoie les données binaires de l'image.

### Partie A – Travail à réaliser

1. Paralléliser les tâches de rendu.
2. Limiter le nombre de goroutines en utilisant le modèle producteur/ouvrier (*producer/worker pattern*).
3. Tester différentes méthodes de regroupement des pixels (par ligne, par carré, etc.).
4. Comparer les temps d'exécution et expliquer les résultats.

# Partie B

Dans cette partie, nous allons dissocier le processus de rendu de la boucle principale du jeu (*game loop*).

L'effet le plus notable de cette modification est la correction du problème lié aux entrées utilisateur.

Les fonctions utilisées pour cela sont :

- `startRender` appelle `renderFrame` et place les données binaires obtenues dans une frame.
- `getRender` récupère la frame et crée une `ebiten.Image` à partir de celle-ci.

### Partie B – Travail à réaliser

1. Transformer `done` en un canal (*channel*).
2. Utiliser une goroutine pour placer la frame dans le canal.
3. Utiliser `select` avec un cas `default` afin de vérifier, à chaque mise à jour, si le canal contient une frame, sans bloquer l'exécution.

# Partie C (Bonus)

Nous pouvons également essayer de paralléliser les opérations effectuées dans la boucle `for` de la fonction `escapeIter`.

# Évaluation

- Historique des commits.
- Commentaires dans le code.
- Documentation des améliorations apportées.
- Présentation orale.