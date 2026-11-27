import 'package:flutter/material.dart';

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

  final List<Map<String, dynamic>> _moods = [
    {'name': 'Happy', 'emoji': '😊'},
    {'name': 'Calm', 'emoji': '😌'},
    {'name': 'Grateful', 'emoji': '🥰'},
    {'name': 'Okay', 'emoji': '🙂'},
    {'name': 'Anxious', 'emoji': '😟'},
    {'name': 'Sad', 'emoji': '😢'},
    {'name': 'Angry', 'emoji': '😠'},
    {'name': 'Overwhelmed', 'emoji': '😣'},
    {'name': 'Tired', 'emoji': '😴'},
  ];

  String? _selectedMood;
  int _intensity = 3;
  bool _saving = false;

  Future<void> _saveMood() async {
    if (_selectedMood == null) {
      showToast(context, 'Please select your current mood.');
      return;
    }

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

      showToast(
        context,
        'Unable to save your mood. Please try again.',
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Widget _buildMoodGrid(KPalette colors) {
    final textScale =
        MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.6).toDouble();

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _moods.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        mainAxisExtent: 108 * textScale,
      ),
      itemBuilder: (context, index) {
        final mood = _moods[index];
        final name = mood['name'] as String;
        final emoji = mood['emoji'] as String;
        final selected = _selectedMood == name;

        return Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: _saving
                ? null
                : () {
                    setState(() => _selectedMood = name);
                  },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(
                horizontal: 5,
                vertical: 8,
              ),
              decoration: BoxDecoration(
                color: selected ? colors.soft : colors.sf,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: selected ? colors.pr : colors.ln,
                  width: selected ? 2 : 1,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    emoji,
                    style: const TextStyle(fontSize: 27),
                  ),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      name,
                      maxLines: 1,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: colors.ink,
                        fontSize: 15,
                        fontWeight: selected
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildIntensitySection(KPalette colors) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const CardTitle('How intense is this feeling?'),
        const SizedBox(height: 5),
        Text(
          'Intensity: $_intensity out of 5',
          style: TextStyle(
            color: colors.ink,
            fontSize: 14,
          ),
        ),
        Slider(
          value: _intensity.toDouble(),
          min: 1,
          max: 5,
          divisions: 4,
          label: '$_intensity',
          onChanged: _saving
              ? null
              : (value) {
                  setState(() => _intensity = value.round());
                },
        ),
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('A little'),
            Text('Very intense'),
          ],
        ),
      ],
    );
  }

  Widget _buildNoteSection(KPalette colors) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const CardTitle('Add a note (optional)'),
        const SizedBox(height: 10),
        TextField(
          controller: _noteController,
          enabled: !_saving,
          minLines: 4,
          maxLines: 4,
          maxLength: 500,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            hintText: 'What might be influencing how you feel?',
            filled: true,
            fillColor: colors.sf,
            contentPadding: const EdgeInsets.all(14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: colors.ln),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: colors.pr,
                width: 1.5,
              ),
            ),
          ),
        ),
      ],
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
              onPressed: () {
                AppRouter.instance.go(KPage.home);
              },
              icon: const Icon(Icons.arrow_back_rounded),
              tooltip: 'Back to Home',
            ),
            const Expanded(
              child: Text(
                'Daily Mood Check-in',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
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

        const SizedBox(height: 28),

        _buildIntensitySection(colors),

        const SizedBox(height: 24),

        _buildNoteSection(colors),

        const SizedBox(height: 20),

        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _saving ? null : _saveMood,
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 15),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(30),
              ),
            ),
            child: _saving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                    ),
                  )
                : const Text('Save Mood Check-in'),
          ),
        ),

        const SizedBox(height: 12),

        const Center(
          child: Note(
            'Your entries are private to your account.',
          ),
        ),

        const SizedBox(height: 12),
      ],
    );
  }
}
