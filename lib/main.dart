import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() {
  runApp(const MemoryGameApp());
}

class MemoryGameApp extends StatelessWidget {
  const MemoryGameApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Memória Játék',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      home: const MainMenuPage(),
    );
  }
}

enum GameMode { single, twoPlayers, vsAi }

class Difficulty {
  final String title;
  final int columns;
  final int rows;
  final int seconds;

  const Difficulty({
    required this.title,
    required this.columns,
    required this.rows,
    required this.seconds,
  });

  int get cardCount => columns * rows;
  int get pairCount => cardCount ~/ 2;
}

const List<Difficulty> difficulties = [
  Difficulty(title: '4 x 4', columns: 4, rows: 4, seconds: 60),
  Difficulty(title: '4 x 5', columns: 4, rows: 5, seconds: 120),
  Difficulty(title: '4 x 6', columns: 4, rows: 6, seconds: 180),
];

class MemoryCardModel {
  final int id;
  final String value;
  bool isFlipped;
  bool isMatched;

  MemoryCardModel({
    required this.id,
    required this.value,
    this.isFlipped = false,
    this.isMatched = false,
  });
}

class MainMenuPage extends StatelessWidget {
  const MainMenuPage({super.key});

  void _goToDifficulty(BuildContext context, GameMode mode) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DifficultyPage(mode: mode),
      ),
    );
  }

  void _exitApp(BuildContext context) {
    if (kIsWeb) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Webes futtatásnál a böngészőfül nem zárható be programból.'),
        ),
      );
      return;
    }
    SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Memória Játék - Főmenü'),
        centerTitle: true,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.extension, size: 90, color: Colors.indigo),
                const SizedBox(height: 16),
                const Text(
                  'Válassz játékmódot',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 30),
                ElevatedButton(
                  onPressed: () => _goToDifficulty(context, GameMode.single),
                  child: const Padding(
                    padding: EdgeInsets.all(14),
                    child: Text('1 játékos'),
                  ),
                ),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: () => _goToDifficulty(context, GameMode.twoPlayers),
                  child: const Padding(
                    padding: EdgeInsets.all(14),
                    child: Text('2 játékos'),
                  ),
                ),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: () => _goToDifficulty(context, GameMode.vsAi),
                  child: const Padding(
                    padding: EdgeInsets.all(14),
                    child: Text('Játék a gép ellen'),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.tonal(
                  onPressed: () => _exitApp(context),
                  child: const Padding(
                    padding: EdgeInsets.all(14),
                    child: Text('Kilépés'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class DifficultyPage extends StatelessWidget {
  final GameMode mode;

  const DifficultyPage({super.key, required this.mode});

  String get modeTitle {
    switch (mode) {
      case GameMode.single:
        return '1 játékos';
      case GameMode.twoPlayers:
        return '2 játékos';
      case GameMode.vsAi:
        return 'Játék a gép ellen';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('$modeTitle - Nehézség'),
        centerTitle: true,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: ListView(
            padding: const EdgeInsets.all(24),
            shrinkWrap: true,
            children: difficulties.map((difficulty) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(16),
                    title: Text(
                      difficulty.title,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    subtitle: Text(
                      mode == GameMode.single
                          ? 'Idő: ${difficulty.seconds} mp'
                          : 'Kártyák: ${difficulty.cardCount}',
                    ),
                    trailing: const Icon(Icons.arrow_forward_ios),
                    onTap: () {
                      Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(
                          builder: (_) => GamePage(
                            mode: mode,
                            difficulty: difficulty,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }
}

class GamePage extends StatefulWidget {
  final GameMode mode;
  final Difficulty difficulty;

  const GamePage({
    super.key,
    required this.mode,
    required this.difficulty,
  });

  @override
  State<GamePage> createState() => _GamePageState();
}

class _GamePageState extends State<GamePage> {
  final Random random = Random();

  late List<MemoryCardModel> cards;
  int? firstIndex;
  int? secondIndex;
  bool isBusy = false;

  int player1Score = 0;
  int player2Score = 0;
  int currentPlayer = 1;
  int moves = 0;

  Timer? timer;
  int secondsLeft = 0;

  bool gameFinished = false;

  final Map<int, String> aiSeenCards = {};

  final List<String> availableSymbols = [
    '🍎',
    '🚗',
    '🐶',
    '⚽',
    '🌞',
    '🎈',
    '🍌',
    '🚀',
    '🐱',
    '🎵',
    '🌸',
    '🧩',
    '🍇',
    '🚲',
    '🦋',
    '🎁',
    '🍉',
    '✈️',
    '🐼',
    '🌙',
    '⭐',
    '🔥',
    '🍒',
    '🎮',
    '📚',
    '🎲',
    '🛵',
    '🦄',
    '🏀',
    '🍪',
  ];

  bool get isSinglePlayer => widget.mode == GameMode.single;
  bool get isVsAi => widget.mode == GameMode.vsAi;

  @override
  void initState() {
    super.initState();
    _startNewGame();
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  void _startNewGame() {
    timer?.cancel();

    secondsLeft = widget.difficulty.seconds;
    firstIndex = null;
    secondIndex = null;
    isBusy = false;
    player1Score = 0;
    player2Score = 0;
    currentPlayer = 1;
    moves = 0;
    gameFinished = false;
    aiSeenCards.clear();

    final selectedSymbols =
        availableSymbols.take(widget.difficulty.pairCount).toList();

    final values = [...selectedSymbols, ...selectedSymbols]..shuffle(random);

    cards = List.generate(
      values.length,
      (index) => MemoryCardModel(
        id: index,
        value: values[index],
      ),
    );

    if (isSinglePlayer) {
      _startTimer();
    }

    setState(() {});
  }

  void _startTimer() {
    timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || gameFinished) return;

      if (secondsLeft > 0) {
        setState(() {
          secondsLeft--;
        });
      } else {
        timer?.cancel();
        _openResultPage(
          title: 'GAME OVER',
          subtitle: 'Lejárt az idő!',
        );
      }
    });
  }

  void _recordSeenCard(int index) {
    if (!cards[index].isMatched) {
      aiSeenCards[index] = cards[index].value;
    }
  }

  void _removeMatchedFromAiMemory(String value) {
    final keysToRemove = aiSeenCards.entries
        .where((entry) => entry.value == value)
        .map((entry) => entry.key)
        .toList();

    for (final key in keysToRemove) {
      aiSeenCards.remove(key);
    }
  }

  Future<void> _onCardTap(int index) async {
    if (gameFinished || isBusy) return;
    if (cards[index].isFlipped || cards[index].isMatched) return;
    if (isVsAi && currentPlayer == 2) return;

    setState(() {
      cards[index].isFlipped = true;
      _recordSeenCard(index);
    });

    if (firstIndex == null) {
      firstIndex = index;
      return;
    }

    if (secondIndex == null) {
      secondIndex = index;
      moves++;
      isBusy = true;

      await Future.delayed(const Duration(milliseconds: 700));
      await _resolveTurn();
    }
  }

  Future<void> _resolveTurn() async {
    if (firstIndex == null || secondIndex == null) return;

    final first = cards[firstIndex!];
    final second = cards[secondIndex!];

    final isMatch = first.value == second.value;

    if (isMatch) {
      setState(() {
        first.isMatched = true;
        second.isMatched = true;

        if (currentPlayer == 1) {
          player1Score++;
        } else {
          player2Score++;
        }

        _removeMatchedFromAiMemory(first.value);
      });

      await Future.delayed(const Duration(milliseconds: 500));

      if (_allMatched()) {
        _handleGameFinished();
        return;
      }
    } else {
      await Future.delayed(const Duration(milliseconds: 450));

      setState(() {
        first.isFlipped = false;
        second.isFlipped = false;
      });

      if (!isSinglePlayer) {
        setState(() {
          currentPlayer = currentPlayer == 1 ? 2 : 1;
        });
      }
    }

    firstIndex = null;
    secondIndex = null;
    isBusy = false;

    if (isVsAi && currentPlayer == 2 && !gameFinished) {
      await Future.delayed(const Duration(milliseconds: 900));
      _aiPlay();
    }
  }

  bool _allMatched() {
    return cards.every((card) => card.isMatched);
  }

  void _handleGameFinished() {
    timer?.cancel();

    String subtitle;

    if (isSinglePlayer) {
      subtitle =
          'Gratulálok! Lépések száma: $moves\nMaradék idő: $secondsLeft mp';
    } else if (player1Score > player2Score) {
      subtitle = 'Játékos 1 nyert!\nPontok: $player1Score - $player2Score';
    } else if (player2Score > player1Score) {
      subtitle = isVsAi
          ? 'A gép nyert!\nPontok: $player1Score - $player2Score'
          : 'Játékos 2 nyert!\nPontok: $player1Score - $player2Score';
    } else {
      subtitle = 'Döntetlen!\nPontok: $player1Score - $player2Score';
    }

    _openResultPage(
      title: 'JÁTÉK VÉGE',
      subtitle: subtitle,
    );
  }

  Future<void> _aiPlay() async {
    if (!mounted || gameFinished || isBusy || currentPlayer != 2) return;

    isBusy = true;

    final hiddenIndexes = _getHiddenUnmatchedIndexes();
    if (hiddenIndexes.isEmpty) {
      isBusy = false;
      return;
    }

    final int firstChoice = _findKnownFirstChoice() ?? _randomHiddenIndex();

    if (firstChoice == -1) {
      isBusy = false;
      return;
    }

    setState(() {
      cards[firstChoice].isFlipped = true;
      _recordSeenCard(firstChoice);
    });

    firstIndex = firstChoice;

    await Future.delayed(const Duration(milliseconds: 800));

    final int secondChoice = _findMatchingChoiceFor(firstChoice) ??
        _randomHiddenIndex(exclude: firstChoice);

    if (secondChoice == -1) {
      isBusy = false;
      return;
    }

    setState(() {
      cards[secondChoice].isFlipped = true;
      _recordSeenCard(secondChoice);
    });

    secondIndex = secondChoice;
    moves++;

    await Future.delayed(const Duration(milliseconds: 1000));
    await _resolveTurn();
  }

  List<int> _getHiddenUnmatchedIndexes() {
    final indexes = <int>[];

    for (int i = 0; i < cards.length; i++) {
      if (!cards[i].isMatched && !cards[i].isFlipped) {
        indexes.add(i);
      }
    }

    return indexes;
  }

  int _randomHiddenIndex({int? exclude}) {
    final hidden =
        _getHiddenUnmatchedIndexes().where((i) => i != exclude).toList();

    if (hidden.isEmpty) return -1;

    return hidden[random.nextInt(hidden.length)];
  }

  int? _findKnownFirstChoice() {
    final pairMap = <String, List<int>>{};

    aiSeenCards.forEach((index, value) {
      if (!cards[index].isMatched && !cards[index].isFlipped) {
        pairMap.putIfAbsent(value, () => []).add(index);
      }
    });

    for (final entry in pairMap.entries) {
      if (entry.value.length >= 2) {
        return entry.value.first;
      }
    }

    return null;
  }

  int? _findMatchingChoiceFor(int firstChoice) {
    final targetValue = cards[firstChoice].value;

    for (final entry in aiSeenCards.entries) {
      if (entry.key != firstChoice &&
          entry.value == targetValue &&
          !cards[entry.key].isMatched &&
          !cards[entry.key].isFlipped) {
        return entry.key;
      }
    }

    return null;
  }

  void _openResultPage({
    required String title,
    required String subtitle,
  }) {
    if (gameFinished) return;

    gameFinished = true;
    timer?.cancel();

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ResultPage(
          title: title,
          subtitle: subtitle,
          mode: widget.mode,
          difficulty: widget.difficulty,
        ),
      ),
    );
  }

  String _topStatusText() {
    if (isSinglePlayer) {
      return 'Lépések: $moves    Idő: $secondsLeft mp';
    }

    if (isVsAi) {
      return currentPlayer == 1
          ? 'Most következik: Játékos 1'
          : 'Most következik: Gép';
    }

    return 'Most következik: Játékos $currentPlayer';
  }

  Widget _buildScoreBoard() {
    if (isSinglePlayer) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.indigo.shade50,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              children: [
                const Text(
                  'Játékos 1',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  '$player1Score',
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Column(
              children: [
                Text(
                  isVsAi ? 'Gép' : 'Játékos 2',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  '$player2Score',
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResponsiveGrid() {
    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 8.0;
        final columns = widget.difficulty.columns;
        final rows = widget.difficulty.rows;

        final totalHorizontalSpacing = (columns - 1) * spacing;
        final totalVerticalSpacing = (rows - 1) * spacing;

        final cardWidth =
            (constraints.maxWidth - totalHorizontalSpacing) / columns;
        final cardHeight =
            (constraints.maxHeight - totalVerticalSpacing) / rows;

        final aspectRatio = cardWidth / cardHeight;

        double fontSize = 30;
        if (rows >= 6) {
          fontSize = 18;
        } else if (rows >= 5) {
          fontSize = 22;
        }

        return GridView.builder(
          itemCount: cards.length,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: spacing,
            mainAxisSpacing: spacing,
            childAspectRatio: aspectRatio,
          ),
          itemBuilder: (context, index) {
            final card = cards[index];
            final showFront = card.isFlipped || card.isMatched;

            return GestureDetector(
              onTap: () => _onCardTap(index),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                decoration: BoxDecoration(
                  color: showFront
                      ? (card.isMatched ? Colors.green.shade200 : Colors.white)
                      : Colors.indigo,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.black12,
                    width: 1,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      blurRadius: 4,
                      color: Colors.black12,
                      offset: Offset(1, 2),
                    ),
                  ],
                ),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Text(
                        showFront ? card.value : '?',
                        style: TextStyle(
                          fontSize: fontSize,
                          fontWeight: FontWeight.bold,
                          color: showFront ? Colors.black87 : Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Memória Játék - ${widget.difficulty.title}'),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _topStatusText(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Expanded(
                child: _buildResponsiveGrid(),
              ),
              const SizedBox(height: 8),
              _buildScoreBoard(),
            ],
          ),
        ),
      ),
    );
  }
}

class ResultPage extends StatelessWidget {
  final String title;
  final String subtitle;
  final GameMode mode;
  final Difficulty difficulty;

  const ResultPage({
    super.key,
    required this.title,
    required this.subtitle,
    required this.mode,
    required this.difficulty,
  });

  void _restart(BuildContext context) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => GamePage(
          mode: mode,
          difficulty: difficulty,
        ),
      ),
    );
  }

  void _goToMenu(BuildContext context) {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const MainMenuPage()),
      (route) => false,
    );
  }

  void _exit(BuildContext context) {
    if (kIsWeb) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Webes futtatásnál a böngészőfül nem zárható be programból.'),
        ),
      );
      return;
    }
    SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final bool isGameOver = title == 'GAME OVER';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Eredmény'),
        centerTitle: true,
        automaticallyImplyLeading: false,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(
                  isGameOver ? Icons.cancel : Icons.emoji_events,
                  size: 90,
                  color: isGameOver ? Colors.red : Colors.amber,
                ),
                const SizedBox(height: 20),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 20),
                ),
                const SizedBox(height: 30),
                ElevatedButton(
                  onPressed: () => _restart(context),
                  child: const Padding(
                    padding: EdgeInsets.all(14),
                    child: Text('Újra'),
                  ),
                ),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: () => _goToMenu(context),
                  child: const Padding(
                    padding: EdgeInsets.all(14),
                    child: Text('Menü'),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.tonal(
                  onPressed: () => _exit(context),
                  child: const Padding(
                    padding: EdgeInsets.all(14),
                    child: Text('Kilépés'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}