import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models/task.dart';
import '../theme/app_theme.dart';
import '../utils/date_labels.dart';
import '../utils/haptics.dart';
import 'key_button.dart';
import 'spring.dart';
import 'strike_text.dart';
import 'surface.dart';
import 'task_actions.dart';
import 'task_buttons.dart';
import 'task_check.dart';
import 'task_steps.dart';

// The tasks as a pile of cards. The next one lies in front, with its title in
// large type. The others look out from below it, and come to the front when you
// tap them.
class TaskPile extends StatefulWidget {
  const TaskPile({
    super.key,
    required this.tasks,
    required this.now,
    required this.hasTasks,
    required this.onAdd,
    required this.onSeeAll,
  });

  // What still has to be done, starting with the nearest deadline.
  final List<Task> tasks;
  final DateTime now;

  // Whether there are any tasks at all, finished ones included.
  final bool hasTasks;
  final VoidCallback onAdd;
  final VoidCallback onSeeAll;

  @override
  State<TaskPile> createState() => _TaskPileState();
}

class _TaskPileState extends State<TaskPile>
    with SingleTickerProviderStateMixin {
  static const _maxCards = 5;

  late final AnimationController _leave;

  // The task you pulled to the front, if it isn't simply the next one.
  int? _pulledId;

  // The card that was in front, on its way out.
  Task? _leaving;

  // Cards that were not there before, which slide in.
  Set<int> _added = const {};

  @override
  void initState() {
    super.initState();
    _leave =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 380),
        )..addStatusListener((status) {
          if (status.isCompleted) setState(() => _leaving = null);
        });
  }

  Task? _frontOf(List<Task> tasks) =>
      tasks.where((task) => task.id == _pulledId).firstOrNull ??
      tasks.firstOrNull;

  @override
  void didUpdateWidget(TaskPile oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = {for (final task in oldWidget.tasks) task.id};
    final now = {for (final task in widget.tasks) task.id};
    _added = now.difference(before);

    final front = _frontOf(oldWidget.tasks);
    if (front != null && !now.contains(front.id)) {
      _pulledId = null;
      if (TickerMode.valuesOf(context).enabled) {
        _leaving = front;
        _leave.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _leave.dispose();
    super.dispose();
  }

  void _pullToFront(Task task) {
    Haptics.tick();
    setState(() {
      _pulledId = task.id;
      _added = const {};
    });
  }

  @override
  Widget build(BuildContext context) {
    final front = _frontOf(widget.tasks);
    final behind = [
      for (final task in widget.tasks)
        if (task != front) task,
    ];
    // When not every task fits, the last card says how many are left.
    final isFull = behind.length > _maxCards - 1;
    final shown = isFull ? behind.sublist(0, _maxCards - 2) : behind;
    final left = behind.length - shown.length;

    return LayoutBuilder(
      builder: (context, constraints) {
        final layout = _PileLayout.of(context, constraints.maxWidth);
        final face = front == null
            ? layout.front(_emptyTitle)
            : layout.frontOf(front);
        // The keys all have the same type. A card is only recognized by an equal
        // key of that type, and otherwise it would jump instead of move.
        final cards = <Widget>[
          _PileCard(
            key: ValueKey<Object>(front?.id ?? 'empty'),
            cardsInFront: 0,
            height: face.height,
            startHeight: face.height,
            slidesIn: _added.contains(front?.id),
            isPulled: front != null && front.id == _pulledId,
            front: front == null
                ? _EmptyFace(
                    hint: widget.hasTasks
                        ? 'Nothing is waiting for you'
                        : 'Add the first thing on your mind',
                    face: face,
                    onAdd: widget.onAdd,
                  )
                : _TaskFace(task: front, now: widget.now, face: face),
            back: front == null
                ? null
                : _TaskEdge(task: front, now: widget.now),
            edgeHeight: layout.edge,
          ),
          for (final (i, task) in shown.indexed)
            _PileCard(
              key: ValueKey<Object>(task.id),
              cardsInFront: i + 1,
              height: face.height + (i + 1) * layout.edge,
              // A new card comes out from behind the one in front of it.
              startHeight: _added.contains(task.id)
                  ? face.height + i * layout.edge
                  : null,
              front: _TaskFace(
                task: task,
                now: widget.now,
                face: layout.frontOf(task),
              ),
              back: _TaskEdge(
                task: task,
                now: widget.now,
                onTap: () => _pullToFront(task),
              ),
              edgeHeight: layout.edge,
            ),
          if (isFull)
            _PileCard(
              key: const ValueKey<Object>('left'),
              cardsInFront: shown.length + 1,
              height: face.height + (shown.length + 1) * layout.edge,
              back: _MoreEdge(count: left, onTap: widget.onSeeAll),
              edgeHeight: layout.edge,
            ),
          // An empty pile still shows where the other cards will be.
          if (widget.tasks.isEmpty)
            for (var i = 1; i <= 2; i++)
              _PileCard(
                key: ValueKey<Object>('blank $i'),
                cardsInFront: i,
                height: face.height + i * layout.edge * 0.45,
                edgeHeight: layout.edge,
              ),
        ];
        final leaving = _leaving;

        return Spring(
          value: _heightOf(cards.last),
          builder: (context, height) => SizedBox(
            height: math.max(0, height),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                ...cards.reversed,
                if (leaving != null)
                  _LeavingCard(
                    key: ValueKey('leaving ${leaving.id}'),
                    animation: _leave,
                    height: layout.frontOf(leaving).height,
                    child: _TaskFace(
                      task: leaving.copyWith(isDone: true),
                      now: widget.now,
                      face: layout.frontOf(leaving),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  String get _emptyTitle => widget.hasTasks ? 'All done' : 'Nothing yet';

  static double _heightOf(Widget card) => (card as _PileCard).height;
}

// The sizes that depend on the width of the pile and on the text size setting.
class _PileLayout {
  const _PileLayout(
    this.width,
    this.scaler,
    this.text,
    this.defaultStyle,
    this.edge,
  );

  factory _PileLayout.of(BuildContext context, double width) {
    // The type is large already, so it follows the text size setting only up
    // to a point.
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    final text = context.text;
    double lineOf(TextStyle style) =>
        scaler.scale(style.fontSize!) * style.height!;
    return _PileLayout(
      width,
      scaler,
      text,
      DefaultTextStyle.of(context).style,
      lineOf(text.title) + 2 + lineOf(text.caption) + 28,
    );
  }

  final double width;
  final TextScaler scaler;
  final AppText text;
  final TextStyle defaultStyle;

  // How much of a card is visible below the one in front of it.
  final double edge;

  _Face frontOf(Task task) =>
      front(task.title, note: task.note, steps: task.steps);

  _Face front(
    String title, {
    String note = '',
    List<TaskStep> steps = const [],
  }) => _Face.of(
    title,
    note: note,
    steps: steps,
    defaultStyle: defaultStyle,
    width: width - AppGrid.cardPadding - _Face.left,
    scaler: scaler,
    text: text,
  );
}

// The front of a card, with its title as large as it can be without splitting
// a word or running over too many lines, the start of its note, and all of its
// steps.
class _Face {
  const _Face(
    this.title,
    this.style,
    this.maxLines,
    this.note,
    this.scaler,
    this.captionHeight,
    this.height,
  );

  factory _Face.of(
    String title, {
    required String note,
    required List<TaskStep> steps,
    required TextStyle defaultStyle,
    required double width,
    required TextScaler scaler,
    required AppText text,
  }) {
    TextPainter painterFor(String words, TextStyle style, int maxLines) =>
        TextPainter(
          text: TextSpan(text: words, style: style),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
          maxLines: maxLines,
          ellipsis: _dots,
        );

    late TextStyle style;
    late int maxLines;
    late double textHeight;
    for (final (size, lines, height) in const [
      (52.0, 2, 1.04),
      (44.0, 3, 1.04),
      (34.0, 4, 1.04),
      (26.0, 6, 1.18),
    ]) {
      style = text.display(size, height: height);
      maxLines = lines;
      final painter = painterFor(title, style, maxLines)..layout();
      // This is only sure to be a whole word while there is no limit.
      final longestWord = painter.minIntrinsicWidth;
      painter.layout(maxWidth: width);
      textHeight = painter.height;
      final fits = !painter.didExceedMaxLines && longestWord <= width;
      painter.dispose();
      if (fits) break;
    }
    var shownNote = '';
    if (note.isNotEmpty) {
      final noteStyle = defaultStyle.merge(text.caption);
      final painter = painterFor(note, noteStyle, noteLines)
        ..layout(maxWidth: width);
      shownNote = _shownBy(painter, note);
      textHeight += _aboveNote + painter.height;
      painter.dispose();
    }
    if (steps.isNotEmpty) {
      textHeight += _aboveSteps;
      textHeight += TaskSteps.heightOf(
        steps,
        style: defaultStyle.merge(TaskSteps.styleOf(text)),
        scaler: scaler,
        width: width,
      );
    }
    // Next to the buttons, a long caption takes two lines.
    final captionHeight = math.max(
      TaskButtons.buttonSize.height,
      scaler.scale(text.accent.fontSize!) * text.accent.height! * 2,
    );
    return _Face(
      title,
      style,
      maxLines,
      shownNote,
      scaler,
      captionHeight,
      _above +
          captionHeight +
          _aboveTitle +
          textHeight +
          _belowText +
          keySize.height +
          _below,
    );
  }

  // Text that is cut off within a line ends in dots by itself. This adds them
  // when it is cut off between two lines.
  static String _shownBy(TextPainter painter, String text) {
    if (!painter.didExceedMaxLines) return text;
    final lastLine = Offset(0, painter.height - 1);
    final end = painter
        .getLineBoundary(painter.getPositionForOffset(lastLine))
        .end;
    return text.startsWith('\n', end)
        ? '${text.substring(0, end)}$_dots'
        : text;
  }

  // The words start a little further to the right than in a list.
  static const left = AppGrid.cardPadding + 2;
  static const noteLines = 4;
  static const _dots = '\u2026';
  static const _above = 12.0;
  static const _aboveTitle = 4.0;
  static const _aboveNote = 8.0;
  static const _aboveSteps = 6.0;
  static const _belowText = 28.0;
  static const _below = 22.0;
  static const keySize = Size(86, 60);

  final String title;
  final TextStyle style;
  final int maxLines;

  // The part of the note that there is room for.
  final String note;
  final TextScaler scaler;
  final double captionHeight;
  final double height;
}

// One card. It reaches from the top of the pile down to its own edge, so there
// is never a hole when a card in between is gone.
class _PileCard extends StatefulWidget {
  const _PileCard({
    super.key,
    required this.cardsInFront,
    required this.height,
    this.startHeight,
    this.slidesIn = false,
    this.isPulled = false,
    this.front,
    this.back,
    required this.edgeHeight,
  });

  static const radius = 30.0;

  final int cardsInFront;
  final double height;
  final double? startHeight;
  final bool slidesIn;

  // Whether you tapped this card to bring it to the front.
  final bool isPulled;

  // What the card shows when it is in front, and what it shows at its edge
  // when it isn't.
  final Widget? front;
  final Widget? back;
  final double edgeHeight;

  @override
  State<_PileCard> createState() => _PileCardState();
}

class _PileCardState extends State<_PileCard>
    with SingleTickerProviderStateMixin {
  // Runs while a pulled card slides up over the others. It starts with the
  // part that you could see already, so nothing is covered all of a sudden.
  late final _lift = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 340),
    value: 1,
  );
  double _liftFrom = 0;

  @override
  void didUpdateWidget(_PileCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.isPulled || oldWidget.isPulled) return;
    if (MediaQuery.disableAnimationsOf(context)) return;
    _liftFrom = oldWidget.height - oldWidget.edgeHeight;
    _lift.forward(from: 0);
  }

  @override
  void dispose() {
    _lift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Positioned.fill(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: widget.slidesIn && !still ? 1 : 0, end: 0),
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
        builder: (context, away, child) => Transform.translate(
          offset: Offset(away * 420, 0),
          child: Opacity(opacity: 1 - away, child: child),
        ),
        child: Align(
          alignment: Alignment.topCenter,
          child: Spring(
            value: widget.height,
            from: widget.startHeight,
            builder: (context, height) => SizedBox(
              height: math.max(0, height),
              child: AnimatedBuilder(
                animation: _lift,
                builder: (context, surface) {
                  final lifted = Curves.easeOutCubic.transform(_lift.value);
                  final top = _liftFrom * (1 - lifted);
                  return Padding(
                    padding: EdgeInsets.only(top: math.min(top, height)),
                    child: surface,
                  );
                },
                child: _surface(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _surface() {
    final front = widget.front;
    final back = widget.back;
    final surfaces = context.surfaces;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: widget.cardsInFront.toDouble()),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOut,
      builder: (context, depth, _) {
        final inFront = (1 - depth).clamp(0.0, 1.0);
        // One side fades out before the other fades in.
        final frontOpacity = ((inFront - 0.4) / 0.6).clamp(0.0, 1.0);
        final backOpacity = (1 - inFront / 0.4).clamp(0.0, 1.0);
        return Surface(
          style: surfaces.cardBehind(depth),
          radius: _PileCard.radius,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(_PileCard.radius),
            child: Stack(
              children: [
                if (front != null && frontOpacity > 0)
                  Positioned.fill(
                    key: const ValueKey('front'),
                    child: Opacity(opacity: frontOpacity, child: front),
                  ),
                if (back != null && backOpacity > 0)
                  Positioned(
                    key: const ValueKey('back'),
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: widget.edgeHeight,
                    child: Opacity(opacity: backOpacity, child: back),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// The front card after its task is finished. It is thrown off the pile.
class _LeavingCard extends StatelessWidget {
  const _LeavingCard({
    super.key,
    required this.animation,
    required this.height,
    required this.child,
  });

  final Animation<double> animation;
  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 0,
      right: 0,
      top: 0,
      height: height,
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: AnimatedBuilder(
            animation: animation,
            builder: (context, child) {
              final gone = Curves.easeInCubic.transform(animation.value);
              return Transform.translate(
                offset: Offset(gone * 460, gone * -20),
                child: Transform.rotate(
                  angle: gone * 0.14,
                  child: Opacity(opacity: 1 - gone * 0.6, child: child),
                ),
              );
            },
            child: Surface(
              style: context.surfaces.front,
              radius: _PileCard.radius,
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

// The front of a card with a task on it.
class _TaskFace extends StatelessWidget {
  const _TaskFace({required this.task, required this.now, required this.face});

  final Task task;
  final DateTime now;
  final _Face face;

  @override
  Widget build(BuildContext context) {
    // The marker waits in front of the title, between the text and the edge.
    const lead = 13.0;
    return TaskGestures(
      task: task,
      offerUndo: true,
      canDelete: false,
      builder: (context, strike, toggle) => _FaceLayout(
        face: face,
        caption: dueLabel(context, task, now),
        isOverdue: task.isOverdue(now),
        title: StrikeText(
          face.title,
          strike: strike,
          style: face.style,
          maxLines: face.maxLines,
          textScaler: face.scaler,
          lead: lead,
          showMarker: true,
          gapColor: context.colors.frontCard,
        ),
        // While a finished card flies away, it keeps its pin.
        buttons: TaskButtons(
          task: task.copyWith(isDone: false),
          canDelete: false,
          color: context.colors.textMuted,
        ),
        steps: task.steps.isEmpty
            ? null
            : TaskSteps(task: task, left: _Face.left, textScaler: face.scaler),
        hint: 'Drag across to finish',
        action: KeyButton(
          onTap: toggle,
          style: AppSurfaces.violetKey,
          radius: 20,
          tooltip: 'Mark as done',
          child: const Icon(
            Icons.check_rounded,
            size: 32,
            color: AppColors.onPrimary,
          ),
        ),
      ),
    );
  }
}

// The front of the pile when there is nothing left to do.
class _EmptyFace extends StatelessWidget {
  const _EmptyFace({
    required this.hint,
    required this.face,
    required this.onAdd,
  });

  final String hint;
  final _Face face;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => _FaceLayout(
    face: face,
    title: Text(
      face.title,
      style: face.style,
      maxLines: face.maxLines,
      textScaler: face.scaler,
    ),
    hint: hint,
    action: KeyButton(
      onTap: onAdd,
      style: AppSurfaces.violetKey,
      radius: 20,
      tooltip: 'Add a task',
      child: const Icon(
        Icons.add_rounded,
        size: 32,
        color: AppColors.onPrimary,
      ),
    ),
  );
}

class _FaceLayout extends StatelessWidget {
  const _FaceLayout({
    required this.face,
    this.caption = '',
    this.isOverdue = false,
    this.buttons,
    required this.title,
    this.steps,
    required this.hint,
    required this.action,
  });

  final _Face face;
  final String caption;
  final bool isOverdue;
  final Widget? buttons;
  final Widget title;
  final Widget? steps;
  final String hint;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    return OverflowBox(
      alignment: Alignment.topCenter,
      minHeight: face.height,
      maxHeight: face.height,
      child: Padding(
        padding: const EdgeInsets.only(top: _Face._above, bottom: _Face._below),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: face.captionHeight,
              padding: EdgeInsets.only(
                left: _Face.left,
                right: AppGrid.cardPadding - TaskButtons.inset,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      caption,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textScaler: face.scaler,
                      style: context.text.accent.copyWith(
                        color: isOverdue ? context.colors.dangerText : null,
                      ),
                    ),
                  ),
                  ?buttons,
                ],
              ),
            ),
            const SizedBox(height: _Face._aboveTitle),
            _line(title),
            if (face.note.isNotEmpty) ...[
              const SizedBox(height: _Face._aboveNote),
              _line(
                Text(
                  face.note,
                  maxLines: _Face.noteLines,
                  overflow: TextOverflow.ellipsis,
                  textScaler: face.scaler,
                  style: context.text.caption,
                ),
              ),
            ],
            if (steps case final steps?) ...[
              const SizedBox(height: _Face._aboveSteps),
              steps,
            ],
            const Spacer(),
            _line(
              Row(
                children: [
                  Expanded(
                    child: Text(
                      hint,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textScaler: face.scaler,
                      style: context.text.caption,
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox.fromSize(size: _Face.keySize, child: action),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _line(Widget child) => Padding(
    padding: const EdgeInsets.only(
      left: _Face.left,
      right: AppGrid.cardPadding,
    ),
    child: child,
  );
}

// The part of a card that looks out from below the one in front of it.
class _TaskEdge extends StatelessWidget {
  const _TaskEdge({required this.task, required this.now, this.onTap});

  final Task task;
  final DateTime now;
  final VoidCallback? onTap;

  // "2 of 5", because there is no room for the steps themselves.
  String get _progress {
    final done = task.steps.where((step) => step.isDone).length;
    return '$done of ${task.steps.length}';
  }

  @override
  Widget build(BuildContext context) {
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: TaskGestures(
        task: task,
        offerUndo: true,
        builder: (context, strike, toggle) => Row(
          children: [
            Expanded(
              child: Semantics(
                container: true,
                button: true,
                hint: 'Brings this task to the front',
                child: InkWell(
                  onTap: onTap,
                  child: Container(
                    height: double.infinity,
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.only(left: _Face.left),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: StrikeText(
                                task.title,
                                strike: strike,
                                style: context.text.title,
                                maxLines: 1,
                              ),
                            ),
                            if (task.isPinned)
                              Padding(
                                padding: const EdgeInsets.only(left: 6),
                                child: Icon(
                                  Icons.push_pin_rounded,
                                  size: 16,
                                  color: context.colors.mark,
                                  semanticLabel: 'Pinned',
                                ),
                              ),
                            if (task.steps.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(left: 8),
                                child: Text(
                                  _progress,
                                  style: context.text.caption,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          dueLabel(context, task, now),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.caption.copyWith(
                            color: task.isOverdue(now)
                                ? context.colors.dangerText
                                : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            TaskCheck(
              title: task.title,
              isDone: task.isDone,
              strike: strike,
              onTap: toggle,
            ),
            const SizedBox(width: AppGrid.cardPadding - TaskCheck.inset),
          ],
        ),
      ),
    );
  }
}

// The last card, when there are more tasks than the pile can show.
class _MoreEdge extends StatelessWidget {
  const _MoreEdge({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      child: InkWell(
        onTap: () {
          Haptics.press();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.only(
            left: _Face.left,
            right: AppGrid.cardPadding,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'See $count more',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: MediaQuery.textScalerOf(
                    context,
                  ).clamp(maxScaleFactor: 1.3),
                  style: context.text.title.copyWith(
                    color: context.colors.accentText,
                  ),
                ),
              ),
              Icon(
                Icons.arrow_forward_rounded,
                color: context.colors.accentText,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
