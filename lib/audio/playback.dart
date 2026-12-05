import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import '../app_analytics.dart';
import '../mushaf/quran.dart';
import '../mushaf/reading_widgets.dart';
import 'audio_library.dart';
import 'ayah_timing.dart';
import 'reciter.dart';

enum PlaybackIssue { unavailableSurah, unavailableAyah, failed }

class RecitationState {
  const RecitationState({
    this.reciter = Reciter.alafasy,
    this.activeReciter,
    this.activeSurah,
    this.currentAyah,
    this.playing = false,
    this.loading = false,
    this.canRepeat = true,
    this.speed = 1,
    this.repeat = false,
    this.sleepDeadline,
    this.issue,
  });

  final Reciter reciter;
  final Reciter? activeReciter;
  final int? activeSurah;
  final AyahRef? currentAyah;
  AyahRef? get playingAyah => playing ? currentAyah : null;
  final bool playing;
  final bool loading;
  final bool canRepeat;
  final double speed;
  final bool repeat;
  final DateTime? sleepDeadline;
  final PlaybackIssue? issue;
}

typedef _Request = ({Reciter reciter, Surah surah, int? ayah});

final recitationProvider =
    NotifierProvider<RecitationController, RecitationState>(
      RecitationController.new,
    );

class RecitationController extends Notifier<RecitationState> {
  AudioPlayer? _player;
  final _subscriptions = <StreamSubscription<dynamic>>[];
  Future<void> _pending = Future.value();
  Reciter _reciter = Reciter.alafasy;
  _Request? _request;
  Object? _playAttempt;
  List<AyahTiming> _timings = const [];
  AyahTiming? _clip;
  Uri? _wholeSurah;
  bool _reportSurahStart = false;
  bool _loading = false;
  bool _repeat = false;
  double _speed = 1;
  DateTime? _sleepDeadline;
  Timer? _sleepTimer;
  PlaybackIssue? _issue;

  @override
  RecitationState build() {
    ref.onDispose(() {
      _sleepTimer?.cancel();
      for (final subscription in _subscriptions) {
        unawaited(subscription.cancel());
      }
      unawaited(_player?.dispose());
    });
    return const RecitationState();
  }

  void selectReciter(Reciter reciter) {
    if (_reciter == reciter) return;
    _reciter = reciter;
    _publish();
    unawaited(ref.read(analyticsProvider).reciterSelected(reciter.name));
  }

  Future<void> playSurah(Surah surah) => _start(surah);
  Future<void> playAyah(Surah surah, int ayah) => _start(surah, ayah: ayah);

  Future<void> _start(Surah surah, {int? ayah}) {
    final reciter = _reciter;
    return _run(() async {
      if (!reciter.hasSurah(surah.number)) {
        _issue = PlaybackIssue.unavailableSurah;
        return;
      }
      _loading = true;
      _publish();
      try {
        final library = await ref.read(audioLibraryProvider.future);
        final timings = await library.timingsFor(reciter, surah);
        final selected = timings
            .where((timing) => timing.ayah == ayah)
            .firstOrNull;
        if (ayah != null && !reciter.hasAyahFiles && selected == null) {
          _issue = PlaybackIssue.unavailableAyah;
          return;
        }
        final player = await _getPlayer();
        await player.pause();
        _request = null;

        final request = (reciter: reciter, surah: surah, ayah: ayah);
        final wholeSurah = library.audioFor(reciter, surah);
        final clip = selected ?? (_repeat ? timings.firstOrNull : null);
        if (wholeSurah != null) {
          await player.setAudioSource(_surahSource(request, wholeSurah, clip));
        } else {
          final numbers = ayah == null
              ? surah.ayahs.map((item) => item.ref.ayah)
              : [ayah];
          await player.setAudioSources([
            for (final number in numbers)
              AudioSource.uri(
                library.audioFor(reciter, surah, ayah: number)!,
                tag: _mediaItem(request, number),
              ),
          ]);
        }
        await player.setLoopMode(
          _repeat && (reciter.hasAyahFiles || clip != null)
              ? LoopMode.one
              : LoopMode.off,
        );
        _request = request;
        _timings = timings;
        _wholeSurah = wholeSurah;
        _clip = clip;
        _reportSurahStart = ayah == null;
        _play(player);
      } finally {
        _loading = false;
      }
    });
  }

  Future<void> togglePlayback() => _run(() async {
    final player = _player;
    final request = _request;
    if (player == null || request == null) return;
    if (player.processingState == ProcessingState.completed) {
      _reportSurahStart = request.ayah == null;
      await player.seek(Duration.zero, index: 0);
      if (!player.playing) _play(player);
    } else if (player.playing) {
      await player.pause();
    } else {
      _play(player);
    }
  });

  Future<void> setSpeed(double speed) => _run(() async {
    await _player?.setSpeed(speed);
    _speed = speed;
  });

  Future<void> setRepeat(bool repeat) => _run(() async {
    final player = _player;
    final request = _request;
    final url = _wholeSurah;
    if (player != null && request != null) {
      if (url != null && request.ayah == null) {
        final from = player.position + (_clip?.start ?? Duration.zero);
        final clip = repeat
            ? _timingAt(from) ??
                  _timings.where((item) => item.start >= from).firstOrNull ??
                  _timings.lastOrNull
            : null;
        if (repeat && clip == null) return;
        final wasPlaying = player.playing;
        _loading = true;
        _publish();
        try {
          await player.pause();
          await player.setAudioSource(
            _surahSource(request, url, clip),
            initialPosition:
                clip == null || from < clip.start || from >= clip.end
                ? (clip == null ? from : Duration.zero)
                : from - clip.start,
          );
          _clip = clip;
          await player.setLoopMode(repeat ? LoopMode.one : LoopMode.off);
          if (wasPlaying) _play(player);
        } finally {
          _loading = false;
        }
      } else {
        await player.setLoopMode(repeat ? LoopMode.one : LoopMode.off);
      }
    }
    _repeat = repeat;
  });

  void setSleepTimer(Duration? duration) {
    _sleepTimer?.cancel();
    _sleepDeadline = duration == null ? null : DateTime.now().add(duration);
    if (duration != null) {
      _sleepTimer = Timer(duration, () {
        _sleepDeadline = null;
        unawaited(_run(() async => _player?.pause()));
      });
    }
    _publish();
  }

  Future<AudioPlayer> _getPlayer() async {
    final existing = _player;
    if (existing != null) return existing;
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());
    final player = AudioPlayer(maxSkipsOnError: 0);
    _player = player;
    _subscriptions.addAll([
      player.playerStateStream.listen((event) {
        if (event.processingState == ProcessingState.completed &&
            event.playing) {
          unawaited(player.pause().catchError((Object _) {}));
        }
        final request = _request;
        if (_reportSurahStart &&
            request != null &&
            event.playing &&
            event.processingState == ProcessingState.ready &&
            ref.mounted) {
          _reportSurahStart = false;
          unawaited(
            ref
                .read(analyticsProvider)
                .audioPlay(
                  surahNumber: request.surah.number,
                  reciterId: request.reciter.name,
                ),
          );
        }
        _publish();
      }),
      player.sequenceStateStream.listen((_) => _publish()),
      player.positionStream.listen((_) {
        if (_wholeSurah != null && _clip == null && _timings.isNotEmpty) {
          _publish();
        }
      }),
      player.errorStream.listen((_) => _playbackFailed(player)),
    ]);
    await player.setSpeed(_speed);
    return player;
  }

  void _play(AudioPlayer player) {
    final attempt = _playAttempt = Object();
    unawaited(
      player.play().catchError((Object _) {
        if (identical(_playAttempt, attempt)) _playbackFailed(player);
      }),
    );
  }

  void _playbackFailed(AudioPlayer player) {
    if (!ref.mounted || _request == null || _loading) return;
    _issue = PlaybackIssue.failed;
    _publish();
    unawaited(player.pause().catchError((Object _) {}));
  }

  Future<void> _run(Future<void> Function() action) {
    final job = _pending.then((_) async {
      if (!ref.mounted) return;
      _issue = null;
      try {
        await action();
      } catch (_) {
        _issue = PlaybackIssue.failed;
      }
      _publish();
    });
    _pending = job;
    return job;
  }

  AudioSource _surahSource(_Request request, Uri url, AyahTiming? clip) {
    final source = AudioSource.uri(url, tag: _mediaItem(request, null));
    if (clip == null) return source;
    return ClippingAudioSource(
      child: source,
      start: clip.start,
      end: clip.end,
      tag: _mediaItem(request, clip.ayah),
    );
  }

  MediaItem _mediaItem(_Request request, int? ayah) => MediaItem(
    id: '${request.reciter.name}:${request.surah.number}:${ayah ?? 0}',
    title: ayah == null
        ? request.surah.name
        : '${request.surah.name} · الآية ${arabicNumber(ayah)}',
    artist: request.reciter.label,
    extras: {'ayah': ?ayah},
  );

  AyahTiming? _timingAt(Duration position) {
    var start = 0;
    var end = _timings.length;
    while (start < end) {
      final middle = (start + end) ~/ 2;
      final timing = _timings[middle];
      if (position < timing.start) {
        end = middle;
      } else if (position >= timing.end) {
        start = middle + 1;
      } else {
        return timing;
      }
    }
    return null;
  }

  void _publish() {
    if (!ref.mounted) return;
    final player = _player;
    final request = _request;
    final processing = player?.processingState;
    final playing =
        !_loading &&
        player?.playing == true &&
        processing != ProcessingState.completed &&
        processing != ProcessingState.idle;
    final canRepeat =
        request == null || request.reciter.hasAyahFiles || _timings.isNotEmpty;
    final loading =
        _loading ||
        processing == ProcessingState.loading ||
        processing == ProcessingState.buffering;
    final tag = player?.sequenceState.currentSource?.tag as MediaItem?;
    final ayah =
        tag?.extras?['ayah'] as int? ??
        (player == null ? null : _timingAt(player.position)?.ayah);
    final currentAyah = !_loading && request != null && ayah != null
        ? (surah: request.surah.number, ayah: ayah)
        : null;
    final next = RecitationState(
      reciter: _reciter,
      activeReciter: request?.reciter,
      activeSurah: request?.surah.number,
      currentAyah: currentAyah,
      playing: playing,
      loading: loading,
      canRepeat: canRepeat,
      speed: _speed,
      repeat: canRepeat && _repeat,
      sleepDeadline: _sleepDeadline,
      issue: _issue,
    );
    final previous = state;
    if (previous.reciter != next.reciter ||
        previous.activeReciter != next.activeReciter ||
        previous.activeSurah != next.activeSurah ||
        previous.currentAyah != next.currentAyah ||
        previous.playing != next.playing ||
        previous.loading != next.loading ||
        previous.canRepeat != next.canRepeat ||
        previous.speed != next.speed ||
        previous.repeat != next.repeat ||
        previous.sleepDeadline != next.sleepDeadline ||
        previous.issue != next.issue) {
      state = next;
    }
  }
}
