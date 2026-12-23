import 'package:flutter/material.dart';

import '../core/design.dart';
import '../data/models.dart';
import '../state/app_controller.dart';
import '../widgets/ui.dart';
import 'material_screen.dart';
import 'smart_review_screen.dart';
import 'upload_screen.dart';

class _StudyData {
  const _StudyData({required this.materials, required this.due});

  final List<MaterialSummary> materials;
  final int due;
}

class StudyScreen extends StatefulWidget {
  const StudyScreen({super.key, this.onProfile});

  final VoidCallback? onProfile;

  @override
  State<StudyScreen> createState() => _StudyScreenState();
}

class _StudyScreenState extends State<StudyScreen> {
  String _query = '';
  String _filter = 'All';

  Future<_StudyData> _load(AppController c) async {
    final materials = await c.repo.listMaterials();
    for (final m in materials) {
      await c.repo.initializeReviewSchedules(m.id);
    }
    final due = await c.repo.reviewDueCount();
    return _StudyData(materials: materials, due: due);
  }

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final p = context.palette;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            AppHeader(onProfile: widget.onProfile),
            Expanded(
              child: Loader<_StudyData>(
                load: () => _load(c),
                builder: (context, data) => Stack(
                  children: [
                    ListView(
                      padding: const EdgeInsets.fromLTRB(18, 4, 18, 150),
                      children: [
                        Text(
                          'Study',
                          style: context.text.headlineLarge?.copyWith(
                            fontSize: 28,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'Your reviewers, turned into games.',
                          style: context.text.bodyMedium?.copyWith(
                            fontSize: 13.5,
                            color: p.muted,
                          ),
                        ),
                        const SizedBox(height: 14),
                        AppCard(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const SmartReviewScreen(),
                            ),
                          ),
                          child: Row(
                            children: [
                              const IconTile(
                                icon: Icons.auto_awesome_rounded,
                                gradient: AppGradients.gold,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Smart Review',
                                      style: context.text.titleSmall,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${data.due} cards due today',
                                      style: context.text.bodySmall?.copyWith(
                                        fontSize: 11.5,
                                        color: p.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(Icons.chevron_right_rounded, color: p.muted),
                            ],
                          ),
                        ),
                        _OverviewCard(data: data),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final f in const ['All', 'PDF', 'DOCX', 'TXT'])
                              _FilterChipButton(
                                label: f,
                                selected: _filter == f,
                                onTap: () => setState(() => _filter = f),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _SearchField(
                          onChanged: (v) =>
                              setState(() => _query = v.trim().toLowerCase()),
                        ),
                        const SizedBox(height: 12),
                        ..._materialList(context, data),
                      ],
                    ),
                    Positioned(
                      right: 20,
                      bottom: 96,
                      child: _UploadFab(onTap: () => openUploadScreen(context)),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _materialList(BuildContext context, _StudyData data) {
    final list = data.materials.where((m) {
      final matchFilter =
          _filter == 'All' || m.fileType.toUpperCase() == _filter;
      final matchQuery = m.title.toLowerCase().contains(_query);
      return matchFilter && matchQuery;
    }).toList();
    if (list.isEmpty) {
      if (data.materials.isEmpty) {
        return [
          AppCard(
            child: EmptyState(
              icon: Icons.menu_book_rounded,
              title: 'No materials yet',
              message: 'Upload a PDF, DOCX or TXT reviewer and STUDIQ will turn it into games.',
              actionLabel: 'Choose a file',
              onAction: () => openUploadScreen(context),
            ),
          ),
        ];
      }
      return [
        AppCard(
          child: EmptyState(
            icon: Icons.search_rounded,
            title: 'No matches',
            message: 'Try another title or file type.',
          ),
        ),
      ];
    }
    return [for (final m in list) _LibraryCard(material: m)];
  }
}

class _OverviewCard extends StatelessWidget {
  const _OverviewCard({required this.data});

  final _StudyData data;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final totalActivities = data.materials.fold<int>(
      0,
      (sum, m) => sum + m.itemCount,
    );
    final totalCards = data.materials.fold<int>(
      0,
      (sum, m) => sum + m.cardCount,
    );
    final knownCards = data.materials.fold<int>(
      0,
      (sum, m) => sum + m.knownCount,
    );
    final mastery = totalCards == 0 ? 0.0 : knownCards / totalCards;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Learning overview',
                  style: context.text.titleSmall,
                ),
              ),
              Pill('${data.materials.length} materials'),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: StatBox(
                  value: '${data.materials.length}',
                  label: 'Materials',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: StatBox(value: '$totalActivities', label: 'Activities'),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: StatBox(value: '${data.due}', label: 'To review'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Average mastery',
                  style: context.text.bodySmall?.copyWith(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: p.muted,
                  ),
                ),
              ),
              Text(
                '${(mastery * 100).round()}%',
                style: context.text.labelLarge?.copyWith(fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SlimProgress(value: mastery),
        ],
      ),
    );
  }
}

class _FilterChipButton extends StatelessWidget {
  const _FilterChipButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          color: selected
              ? p.primary
              : (p.isDark ? p.surfaceStrong : Colors.white),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? p.primary : p.border,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: OrchidPalette.primaryDark,
                    offset: Offset(0, 4),
                    blurRadius: 0,
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: AppTheme.font,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: selected ? OrchidPalette.lightInk : p.ink,
          ),
        ),
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.onChanged});

  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: p.isDark ? p.surfaceStrong : Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: p.border),
        boxShadow: context.softShadow,
      ),
      child: Row(
        children: [
          Icon(Icons.search_rounded, size: 20, color: p.muted),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              onChanged: onChanged,
              style: context.text.titleSmall?.copyWith(
                fontWeight: FontWeight.w500,
              ),
              decoration: InputDecoration(
                hintText: 'Search your materials',
                hintStyle: context.text.titleSmall?.copyWith(
                  fontWeight: FontWeight.w500,
                  color: p.muted,
                ),
                filled: false,
                isDense: true,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _UploadFab extends StatelessWidget {
  const _UploadFab({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          gradient: AppGradients.primary,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: OrchidPalette.primaryDark,
              offset: const Offset(0, 5),
              blurRadius: 0,
            ),
            BoxShadow(
              color: p.shadow.withValues(alpha: 0.26),
              offset: const Offset(4, 10),
              blurRadius: 16,
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.upload_file_rounded,
              color: OrchidPalette.lightInk,
              size: 20,
            ),
            const SizedBox(width: 7),
            Text(
              'Upload',
              style: TextStyle(
                fontFamily: AppTheme.font,
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: OrchidPalette.lightInk,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LibraryCard extends StatelessWidget {
  const _LibraryCard({required this.material});

  final MaterialSummary material;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final known = (material.mastery * 100).round();
    return AppCard(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => MaterialScreen(materialId: material.id),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  material.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.titleSmall?.copyWith(fontSize: 14.5),
                ),
              ),
              const SizedBox(width: 8),
              Pill(material.fileType.toUpperCase()),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            '${material.factCount} key items · ${material.itemCount} activities',
            style: context.text.bodySmall?.copyWith(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: p.muted,
            ),
          ),
          const SizedBox(height: 8),
          SlimProgress(value: material.mastery),
          const SizedBox(height: 7),
          Row(
            children: [
              Expanded(
                child: Text(
                  '$known% known',
                  style: context.text.labelMedium?.copyWith(fontSize: 11.5),
                ),
              ),
              Text(
                '${material.mistakeCount} to review',
                style: context.text.bodySmall?.copyWith(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: p.muted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
