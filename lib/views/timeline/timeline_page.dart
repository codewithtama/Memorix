import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/kartu_model.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/timeline_viewmodel.dart';
import '../kartu/detail_kartu_page.dart';

/// Menu 1: Timeline yang menampilkan seluruh kartu kenangan kuliah secara kronologis.
class TimelinePage extends StatefulWidget {
  const TimelinePage({super.key, required this.onCreateCardTap});

  final VoidCallback onCreateCardTap;

  @override
  State<TimelinePage> createState() => _TimelinePageState();
}

class _TimelinePageState extends State<TimelinePage> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final userId = context.read<AuthViewModel>().currentUser?.id;
    if (userId == null) return;
    await context.read<TimelineViewModel>().loadTimeline(userId);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.memorixColors;
    final textTheme = Theme.of(context).textTheme;
    final timelineVm = context.watch<TimelineViewModel>();
    final items = timelineVm.filteredKartu;
    final throwback = timelineVm.kenanganTahunLalu;

    if (timelineVm.isLoading && items.isEmpty) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text('Memuat kartu kenangan...'),
          ],
        ),
      );
    }

    if (timelineVm.errorMessage != null && items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(Icons.error_outline, size: 42, color: colors.danger),
              const SizedBox(height: 12),
              Text(
                timelineVm.errorMessage!,
                textAlign: TextAlign.center,
                style: textTheme.bodyLarge,
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _refresh,
                icon: const Icon(Icons.refresh),
                label: const Text('Coba lagi'),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _refresh,
      child: CustomScrollView(
        slivers: <Widget>[
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            sliver: SliverToBoxAdapter(
              child: TextField(
                controller: _searchController,
                onChanged: timelineVm.setSearchQuery,
                decoration: InputDecoration(
                  hintText: 'Cari judul, catatan, atau lokasi...',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: timelineVm.searchQuery.isNotEmpty
                      ? IconButton(
                          onPressed: () {
                            _searchController.clear();
                            timelineVm.setSearchQuery('');
                          },
                          tooltip: 'Hapus pencarian',
                          icon: const Icon(Icons.close),
                        )
                      : null,
                ),
              ),
            ),
          ),
          if (throwback.isNotEmpty)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              sliver: SliverToBoxAdapter(
                child: _ThrowbackBanner(kartu: throwback.first),
              ),
            ),
          if (items.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: _EmptyTimelineState(
                isSearching: timelineVm.searchQuery.isNotEmpty,
                onCreateTap: widget.onCreateCardTap,
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              sliver: SliverList.builder(
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final kartu = items[index];
                  final isLast = index == items.length - 1;
                  final showMonthHeader =
                      index == 0 ||
                      items[index - 1].tanggal.year != kartu.tanggal.year ||
                      items[index - 1].tanggal.month != kartu.tanggal.month;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      if (showMonthHeader)
                        _MonthSectionHeader(date: kartu.tanggal),
                      _TimelineCardRow(kartu: kartu, isLast: isLast),
                    ],
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _ThrowbackBanner extends StatelessWidget {
  const _ThrowbackBanner({required this.kartu});

  final KartuModel kartu;

  @override
  Widget build(BuildContext context) {
    final colors = context.memorixColors;
    final textTheme = Theme.of(context).textTheme;
    final tahunLalu = DateFormat('yyyy', 'id_ID').format(kartu.tanggal);

    return InkWell(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => DetailKartuPage(kartu: kartu),
          ),
        );
      },
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: colors.accentMuted,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.accent.withValues(alpha: 0.25)),
        ),
        child: Row(
          children: <Widget>[
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.memory(
                kartu.fotoBlob,
                width: 56,
                height: 56,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Kenangan di tanggal ini ($tahunLalu)',
                    style: textTheme.labelMedium?.copyWith(
                      color: colors.accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    kartu.judul,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleMedium,
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: colors.accent),
          ],
        ),
      ),
    );
  }
}

class _TimelineCardRow extends StatelessWidget {
  const _TimelineCardRow({required this.kartu, required this.isLast});

  final KartuModel kartu;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final colors = context.memorixColors;
    final textTheme = Theme.of(context).textTheme;
    final tanggalFormatted = DateFormat(
      'd MMMM yyyy',
      'id_ID',
    ).format(kartu.tanggal);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            width: 24,
            child: Column(
              children: <Widget>[
                const SizedBox(height: 18),
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: colors.accent,
                    shape: BoxShape.circle,
                  ),
                ),
                if (!isLast)
                  Expanded(child: Container(width: 1.5, color: colors.border)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: InkWell(
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => DetailKartuPage(kartu: kartu),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(14),
                child: _StackedMemoryCard(
                  hasMultiplePhotos: kartu.fotoCount > 1,
                  child: Card(
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        AspectRatio(
                          aspectRatio: 16 / 10,
                          child: Stack(
                            fit: StackFit.expand,
                            children: <Widget>[
                              Hero(
                                tag:
                                    'kartu-foto-${kartu.id ?? kartu.createdAt.millisecondsSinceEpoch}',
                                child: Image.memory(
                                  kartu.fotoBlob,
                                  fit: BoxFit.cover,
                                  width: double.infinity,
                                ),
                              ),
                              Positioned(
                                top: 10,
                                left: 10,
                                child: _DateOverlayPill(date: kartu.tanggal),
                              ),
                              if (kartu.fotoCount > 1)
                                Positioned(
                                  top: 10,
                                  right: 10,
                                  child: _PhotoCountPill(
                                    count: kartu.fotoCount,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  Text(
                                    tanggalFormatted,
                                    style: textTheme.labelMedium?.copyWith(
                                      color: colors.accent,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const Spacer(),
                                  _SyncBadge(isSynced: kartu.isSynced),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                kartu.judul,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.titleLarge,
                              ),
                              if (kartu.catatan.isNotEmpty) ...<Widget>[
                                const SizedBox(height: 4),
                                Text(
                                  kartu.catatan,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.bodyMedium,
                                ),
                              ],
                              if (kartu.lokasiNama != null &&
                                  kartu.lokasiNama!.isNotEmpty) ...<Widget>[
                                const SizedBox(height: 10),
                                Row(
                                  children: <Widget>[
                                    Icon(
                                      Icons.location_on_outlined,
                                      size: 15,
                                      color: colors.textMuted,
                                    ),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        kartu.lokasiNama!,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.labelMedium,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StackedMemoryCard extends StatelessWidget {
  const _StackedMemoryCard({
    required this.hasMultiplePhotos,
    required this.child,
  });

  final bool hasMultiplePhotos;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!hasMultiplePhotos) return child;
    final colors = context.memorixColors;

    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        Positioned(
          left: 12,
          right: 12,
          top: -6,
          bottom: 10,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.accentMuted,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: colors.border),
            ),
          ),
        ),
        Positioned(
          left: 6,
          right: 6,
          top: -3,
          bottom: 5,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.cardSurface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: colors.border),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _PhotoCountPill extends StatelessWidget {
  const _PhotoCountPill({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final colors = context.memorixColors;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: colors.textPrimary.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(Icons.collections_outlined, size: 13, color: Colors.white),
          const SizedBox(width: 4),
          Text(
            '$count foto',
            style: textTheme.labelMedium?.copyWith(
              color: Colors.white,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

class _SyncBadge extends StatelessWidget {
  const _SyncBadge({required this.isSynced});

  final bool isSynced;

  @override
  Widget build(BuildContext context) {
    final colors = context.memorixColors;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isSynced ? colors.accentMuted : colors.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            isSynced ? Icons.cloud_done_outlined : Icons.sd_storage_outlined,
            size: 13,
            color: isSynced ? colors.accent : colors.textMuted,
          ),
          const SizedBox(width: 4),
          Text(
            isSynced ? 'Tercadangkan' : 'Lokal',
            style: textTheme.labelMedium?.copyWith(
              fontSize: 11,
              color: isSynced ? colors.accent : colors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthSectionHeader extends StatelessWidget {
  const _MonthSectionHeader({required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final colors = context.memorixColors;
    final textTheme = Theme.of(context).textTheme;
    final label = DateFormat('MMMM yyyy', 'id_ID').format(date);

    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 10),
      child: Row(
        children: <Widget>[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: colors.accentMuted,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              label,
              style: textTheme.labelLarge?.copyWith(color: colors.accent),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: Divider(color: colors.border)),
        ],
      ),
    );
  }
}

class _DateOverlayPill extends StatelessWidget {
  const _DateOverlayPill({required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final colors = context.memorixColors;
    final textTheme = Theme.of(context).textTheme;
    final day = DateFormat('dd', 'id_ID').format(date);
    final month = DateFormat('MMM', 'id_ID').format(date);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: colors.cardSurface.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            day,
            style: textTheme.titleMedium?.copyWith(
              height: 1.0,
              color: colors.textPrimary,
            ),
          ),
          Text(
            month,
            style: textTheme.labelMedium?.copyWith(
              fontSize: 10,
              height: 1.1,
              color: colors.accent,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyTimelineState extends StatelessWidget {
  const _EmptyTimelineState({
    required this.isSearching,
    required this.onCreateTap,
  });

  final bool isSearching;
  final VoidCallback onCreateTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.memorixColors;
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              isSearching ? Icons.search_off : Icons.auto_stories_outlined,
              size: 48,
              color: colors.textMuted,
            ),
            const SizedBox(height: 14),
            Text(
              isSearching
                  ? 'Tidak ada kartu yang cocok'
                  : 'Belum ada kartu kenangan',
              style: textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              isSearching
                  ? 'Coba kata kunci lain untuk judul, catatan, atau lokasi.'
                  : 'Abadikan momen kuliah pertama Anda dengan foto dan lokasi GPS.',
              style: textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            if (!isSearching) ...<Widget>[
              const SizedBox(height: 18),
              SizedBox(
                width: 210,
                child: FilledButton.icon(
                  onPressed: onCreateTap,
                  icon: const Icon(Icons.add_a_photo_outlined),
                  label: const Text('Buat kartu pertama'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
