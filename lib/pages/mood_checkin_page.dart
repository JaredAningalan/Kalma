import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/wellness_service.dart';
import '../state/app_state.dart';
import '../theme/palette.dart';
import '../widgets/common.dart';

class MoodCheckinPage extends StatefulWidget {
  const MoodCheckinPage({super.key});

  @override
  State<MoodCheckinPage> createState() => _MoodCheckinPageState();
}

class _MoodCheckinPageState extends State<MoodCheckinPage> {
  final TextEditingController _noteController = TextEditingController();

  static const List<({String name, String emoji})> _moods = [
    (name: 'Happy', emoji: '😊'),
    (name: 'Calm', emoji: '😌'),
    (name: 'Grateful', emoji: '🥰'),
    (name: 'Okay', emoji: '🙂'),
    (name: 'Anxious', emoji: '😟'),
    (name: 'Sad', emoji: '😢'),
    (name: 'Angry', emoji: '😠'),
    (name: 'Overwhelmed', emoji: '😣'),
    (name: 'Tired', emoji: '😴'),
  ];

  static const List<String> _intensityWords = [
    'Barely there',
    'Mild',
    'Moderate',
    'Strong',
    'Very strong',
  ];

  String? _selectedMood;
  int _intensity = 3;
  bool _saving = false;

  // Motion tokens. Collapse to zero when the OS asks for reduced motion.
  Duration _dur(int ms) => MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : Duration(milliseconds: ms);

  Future<void> _saveMood() async {
    if (_selectedMood == null) {
      showToast(context, 'Please select your current mood.');
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _saving = true);

    try {
      await WellnessService.instance.saveMood(
        mood: _selectedMood!,
        intensity: _intensity,
        note: _noteController.text.trim(),
      );

      if (!mounted) return;

      showToast(context, 'Your mood check-in has been saved.');
      AppRouter.instance.go(KPage.home);
    } catch (e) {
      if (!mounted) return;

      showToast(context, 'Unable to save your mood. Please try again.');
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  void _selectMood(String name) {
    HapticFeedback.selectionClick();
    FocusScope.of(context).unfocus();
    setState(() => _selectedMood = name);
  }

  // ---------------------------------------------------------------------------
  // Mood grid
  // ---------------------------------------------------------------------------

  Widget _buildMoodGrid(KPalette colors) {
    final textScale =
        MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.6).toDouble();

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _moods.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        mainAxisExtent: 104 * textScale,
      ),
      itemBuilder: (context, index) {
        final mood = _moods[index];
        final selected = _selectedMood == mood.name;

        return Semantics(
          button: true,
          selected: selected,
          enabled: !_saving,
          label: mood.name,
          excludeSemantics: true,
          onTap: _saving ? null : () => _selectMood(mood.name),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: _saving ? null : () => _selectMood(mood.name),
              child: AnimatedContainer(
                duration: _dur(200),
                curve: Curves.easeOut,
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                decoration: BoxDecoration(
                  color: selected ? colors.soft : colors.sf,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: selected ? colors.pr : colors.ln,
                    width: selected ? 2 : 1,
                  ),
                  boxShadow: selected
                      ? [
                          BoxShadow(
                            color: colors.pr.withValues(alpha: 0.18),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ]
                      : const [],
                ),
                child: Stack(
                  children: [
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            mood.emoji,
                            style: const TextStyle(fontSize: 30),
                          ),
                          const SizedBox(height: 8),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              mood.name,
                              maxLines: 1,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: colors.ink,
                                fontSize: 15,
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Check badge: selection is never conveyed by colour alone.
                    Positioned(
                      top: 0,
                      right: 0,
                      child: AnimatedScale(
                        scale: selected ? 1 : 0,
                        duration: _dur(180),
                        curve: Curves.easeOutBack,
                        child: Icon(
                          Icons.check_circle_rounded,
                          size: 20,
                          color: colors.pr,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // Intensity + note (revealed after a mood is chosen)
  // ---------------------------------------------------------------------------

  Widget _sectionCard(KPalette colors, {required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.sf,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.ln),
      ),
      child: child,
    );
  }

  Widget _buildIntensitySection(KPalette colors) {
    final word = _intensityWords[_intensity - 1];
    final muted = colors.ink.withValues(alpha: 0.75);

    return _sectionCard(
      colors,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CardTitle('How strongly are you feeling $_selectedMood?'),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                '$_intensity / 5',
                style: TextStyle(
                  color: colors.pr,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AnimatedSwitcher(
                  duration: _dur(150),
                  child: Text(
                    word,
                    key: ValueKey(word),
                    style: TextStyle(
                      color: colors.ink,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: colors.pr,
              inactiveTrackColor: colors.ln,
              thumbColor: colors.pr,
              overlayColor: colors.pr.withValues(alpha: 0.12),
              trackHeight: 6,
              tickMarkShape: const RoundSliderTickMarkShape(tickMarkRadius: 2),
              activeTickMarkColor: Colors.white.withValues(alpha: 0.7),
              inactiveTickMarkColor: colors.ln,
            ),
            child: Slider(
              value: _intensity.toDouble(),
              min: 1,
              max: 5,
              divisions: 4,
              semanticFormatterCallback: (v) => '${v.round()} of 5, $word',
              onChanged: _saving
                  ? null
                  : (value) {
                      final next = value.round();
                      if (next != _intensity) {
                        HapticFeedback.selectionClick();
                        setState(() => _intensity = next);
                      }
                    },
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('A little', style: TextStyle(color: muted, fontSize: 13)),
              Text('Very intense',
                  style: TextStyle(color: muted, fontSize: 13)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildNoteSection(KPalette colors) {
    return _sectionCard(
      colors,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const CardTitle('Add a note (optional)'),
          const SizedBox(height: 10),
          TextField(
            controller: _noteController,
            enabled: !_saving,
            minLines: 3,
            maxLines: 5,
            maxLength: 500,
            textCapitalization: TextCapitalization.sentences,
            keyboardType: TextInputType.multiline,
            decoration: InputDecoration(
              hintText: 'What might be influencing how you feel?',
              hintStyle: TextStyle(color: colors.ink.withValues(alpha: 0.6)),
              filled: true,
              fillColor: colors.soft,
              contentPadding: const EdgeInsets.all(14),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: colors.ln),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: colors.ln),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: colors.pr, width: 2),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetails(KPalette colors) {
    return AnimatedSize(
      duration: _dur(250),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: _selectedMood == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(top: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildIntensitySection(colors),
                  const SizedBox(height: 16),
                  _buildNoteSection(colors),
                ],
              ),
            ),
    );
  }

  // ---------------------------------------------------------------------------
  // Save button
  // ---------------------------------------------------------------------------

  Widget _buildSaveButton() {
    final ready = _selectedMood != null;

    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: (_saving || !ready) ? null : _saveMood,
        style: ElevatedButton.styleFrom(
          minimumSize: const Size.fromHeight(54),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(30),
          ),
        ),
        child: _saving
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              )
            : Text(
                ready ? 'Save check-in' : 'Choose a mood to continue',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
      ),
    );
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = KPalette.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              onPressed:
                  _saving ? null : () => AppRouter.instance.go(KPage.home),
              icon: const Icon(Icons.arrow_back_rounded),
              tooltip: 'Back to Home',
            ),
            const Expanded(
              child: Text(
                'Daily Mood Check-in',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        const H1('How are you feeling today?'),
        const SizedBox(height: 8),
        const Sub(
          'Take a moment to check in with yourself. '
          'There are no right or wrong feelings.',
        ),
        const SizedBox(height: 24),
        const CardTitle('Choose your mood'),
        const SizedBox(height: 12),
        _buildMoodGrid(colors),
        _buildDetails(colors),
        const SizedBox(height: 24),
        _buildSaveButton(),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ExcludeSemantics(
              child: Icon(
                Icons.lock_outline_rounded,
                size: 16,
                color: colors.ink.withValues(alpha: 0.7),
              ),
            ),
            const SizedBox(width: 6),
            const Flexible(
              child: Note('Your entries are private to your account.'),
            ),
          ],
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}
