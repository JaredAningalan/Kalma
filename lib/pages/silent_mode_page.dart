import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../widgets/common.dart';

class SilentModePage extends StatefulWidget {
  const SilentModePage({super.key});

  @override
  State<SilentModePage> createState() => _SilentModePageState();
}

class _SilentModePageState extends State<SilentModePage> {
  final AudioPlayer _player = AudioPlayer();

  bool _isPlaying = false;
  bool _isLoading = false;
  double _volume = 0.7;
  String? _audioError;

  @override
  void initState() {
    super.initState();
    unawaited(_player.setReleaseMode(ReleaseMode.loop));
    unawaited(_player.setVolume(_volume));
  }

  @override
  void dispose() {
    unawaited(_player.dispose());
    super.dispose();
  }

  Future<void> _togglePlayback() async {
    if (_isLoading) return;

    if (_isPlaying) {
      try {
        await _player.pause();

        if (!mounted) return;

        setState(() {
          _isPlaying = false;
          _audioError = null;
        });
      } catch (_) {
        if (!mounted) return;

        setState(() {
          _audioError = 'Unable to pause the forest ambience.';
        });
      }

      return;
    }

    setState(() {
      _isLoading = true;
      _audioError = null;
    });

    try {
      await _player.setVolume(_volume);

      await _player.play(
        AssetSource('audio/forest_ambience.mp3'),
      );

      if (!mounted) return;

      setState(() {
        _isPlaying = true;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _isPlaying = false;
        _isLoading = false;
        _audioError =
            'Could not play forest ambience. Please check your audio file.';
      });
    }
  }

  Future<void> _changeVolume(double value) async {
    setState(() {
      _volume = value;
    });

    try {
      await _player.setVolume(value);
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _audioError = 'Unable to adjust the audio volume.';
      });
    }
  }

  Future<void> _leaveSilentMode(KPage destination) async {
    try {
      await _player.stop();
    } catch (_) {}

    if (!mounted) return;

    AppRouter.instance.go(destination);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const H1('It’s okay not to speak.'),
        const Sub(
          'Take a break from the noise of everyday life. '
          'Enjoy calming nature sounds or simply rest in silence.',
        ),
        const SizedBox(height: 16),
        KCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const CardTitle('Forest ambience'),
              const SizedBox(height: 6),
              const Sub(
                'Listen to gentle birdsong, rustling leaves, '
                'and the peaceful sounds of nature.',
              ),
              const SizedBox(height: 20),
              Center(
                child: Container(
                  width: 104,
                  height: 104,
                  decoration: BoxDecoration(
                    color: colors.primary.withValues(alpha: 0.10),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.forest_rounded,
                    size: 54,
                    color: colors.primary,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Center(
                child: Text(
                  _isPlaying
                      ? 'Forest ambience is playing'
                      : 'A quiet moment awaits',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: colors.onSurface,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 12),
              Center(
                child: FilledButton.icon(
                  onPressed: _isLoading ? null : _togglePlayback,
                  icon: _isLoading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        )
                      : Icon(
                          _isPlaying
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                        ),
                  label: Text(
                    _isLoading
                        ? 'Loading...'
                        : _isPlaying
                            ? 'Pause sound'
                            : 'Play forest ambience',
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Icon(
                    Icons.volume_down_rounded,
                    color: colors.primary,
                  ),
                  Expanded(
                    child: Slider(
                      value: _volume,
                      min: 0,
                      max: 1,
                      onChanged: _changeVolume,
                    ),
                  ),
                  Icon(
                    Icons.volume_up_rounded,
                    color: colors.primary,
                  ),
                ],
              ),
              if (_audioError != null) ...[
                const SizedBox(height: 8),
                Text(
                  _audioError!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.error,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        const KCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CardTitle('Quiet support'),
              Sub(
                'No voice input or spoken replies. Use text if you want, '
                'or simply do nothing. There is no pressure to respond.',
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        BtnRow(
          KButton(
            'I’m okay to leave',
            () => _leaveSilentMode(KPage.home),
            ghost: true,
          ),
          KButton(
            'Type instead',
            () => _leaveSilentMode(KPage.chat),
          ),
        ),
      ],
    );
  }
}
