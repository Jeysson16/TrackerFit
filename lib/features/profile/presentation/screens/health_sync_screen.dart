import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/health_connect_service.dart';

enum _HealthHistoryMetric {
  steps('Pasos'),
  calories('Kcal'),
  sleep('Sueño'),
  distance('Km');

  const _HealthHistoryMetric(this.label);
  final String label;
}

class HealthSyncScreen extends ConsumerStatefulWidget {
  const HealthSyncScreen({super.key});

  @override
  ConsumerState<HealthSyncScreen> createState() => _HealthSyncScreenState();
}

class _HealthSyncScreenState extends ConsumerState<HealthSyncScreen> {
  static const _deep = Color(0xFF172324);
  static const _accent = Color(0xFF5B48B8);
  static const _mint = Color(0xFF123C32);

  bool _connecting = false;
  bool _syncing = false;
  bool _addingWater = false;
  bool _requestingHistory = false;
  int _historyDays = 7;
  _HealthHistoryMetric _historyMetric = _HealthHistoryMetric.steps;

  DateTime get _today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  String _formatDateLabel(DateTime date) {
    final today = _today;
    final diff = DateUtils.dateOnly(date).difference(today).inDays;
    const months = [
      'ene',
      'feb',
      'mar',
      'abr',
      'may',
      'jun',
      'jul',
      'ago',
      'sep',
      'oct',
      'nov',
      'dic',
    ];
    const weekdays = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
    final shortDate = '${date.day} ${months[date.month - 1]}';
    if (diff == 0) return 'Hoy · $shortDate';
    if (diff == -1) return 'Ayer · $shortDate';
    return '${weekdays[date.weekday - 1]} $shortDate';
  }

  void _selectDate(DateTime date) {
    final normalized = DateUtils.dateOnly(date);
    final clamped = normalized.isAfter(_today) ? _today : normalized;
    ref.read(healthSelectedDateProvider.notifier).state = clamped;
  }

  Future<void> _pickDate(DateTime current) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2020),
      lastDate: _today,
    );
    if (picked != null && mounted) {
      _selectDate(picked);
    }
  }

  Future<void> _connect() async {
    setState(() => _connecting = true);
    final service = ref.read(healthConnectServiceProvider);
    final ok = await service.connect();
    final selectedDate = ref.read(healthSelectedDateProvider);
    ref.invalidate(healthSyncStatusProvider);
    ref.invalidate(healthDailySnapshotProvider);
    ref.invalidate(healthSnapshotForDateProvider(selectedDate));
    ref.invalidate(healthHistoryProvider(_historyDays));
    if (!mounted) return;
    setState(() => _connecting = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Google Fit vinculado correctamente.'
              : 'Concede los permisos en Salud de Android para sincronizar Google Fit.',
        ),
      ),
    );
  }

  Future<void> _authorizeFullHistory() async {
    setState(() => _requestingHistory = true);
    final ok = await ref
        .read(healthConnectServiceProvider)
        .requestHistoryAccess();
    final selectedDate = ref.read(healthSelectedDateProvider);
    ref.invalidate(healthSyncStatusProvider);
    ref.invalidate(healthSnapshotForDateProvider(selectedDate));
    ref.invalidate(healthHistoryProvider(_historyDays));
    if (!mounted) return;
    setState(() => _requestingHistory = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Historial completo autorizado (>30 días).'
              : 'Puedes habilitar el acceso al historial desde Ajustes.',
        ),
      ),
    );
  }

  Future<void> _refresh() async {
    setState(() => _syncing = true);
    final selectedDate = ref.read(healthSelectedDateProvider);
    ref.invalidate(healthSyncStatusProvider);
    ref.invalidate(healthDailySnapshotProvider);
    ref.invalidate(healthSnapshotForDateProvider(selectedDate));
    ref.invalidate(healthHistoryProvider(_historyDays));
    try {
      await Future.wait([
        if (_isSameDay(selectedDate, _today))
          ref.read(healthDailySnapshotProvider.future)
        else
          ref.read(healthSnapshotForDateProvider(selectedDate).future),
        ref.read(healthHistoryProvider(_historyDays).future),
      ]);
    } catch (_) {}
    if (mounted) setState(() => _syncing = false);
  }

  Future<void> _logWater(double liters) async {
    setState(() => _addingWater = true);
    final selectedDate = ref.read(healthSelectedDateProvider);
    final now = DateTime.now();
    final timestamp = _isSameDay(selectedDate, _today)
        ? now
        : DateTime(
            selectedDate.year,
            selectedDate.month,
            selectedDate.day,
            12,
            0,
          );
    final ok = await ref
        .read(healthConnectServiceProvider)
        .saveWater(liters: liters, timestamp: timestamp);
    ref.invalidate(healthDailySnapshotProvider);
    ref.invalidate(healthSnapshotForDateProvider(selectedDate));
    ref.invalidate(healthHistoryProvider(_historyDays));
    if (!mounted) return;
    setState(() => _addingWater = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? '+${(liters * 1000).round()} ml guardados.'
              : 'Conecta y autoriza hidratación primero.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selectedDate = ref.watch(healthSelectedDateProvider);
    final isToday = _isSameDay(selectedDate, _today);
    final statusAsync = ref.watch(healthSyncStatusProvider);
    final snapshotAsync = isToday
        ? ref.watch(healthDailySnapshotProvider)
        : ref.watch(healthSnapshotForDateProvider(selectedDate));
    final historyAsync = ref.watch(healthHistoryProvider(_historyDays));
    final status = statusAsync.valueOrNull;
    final isConnected = status?.isConnected ?? false;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7F2),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF5F7F2),
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Google Fit',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: _deep,
            letterSpacing: -0.5,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Actualizar permisos',
            onPressed: _connecting ? null : _connect,
            icon: _connecting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.verified_user_outlined, color: _deep),
          ),
          IconButton(
            tooltip: 'Ajustes',
            onPressed: () => ref
                .read(healthConnectServiceProvider)
                .openHealthConnectSettings(),
            icon: const Icon(Icons.settings_outlined, color: _deep),
          ),
          IconButton(
            tooltip: 'Sincronizar ahora',
            onPressed: _syncing ? null : _refresh,
            icon: _syncing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded, color: _deep),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
          children: [
            if (!isConnected) ...[
              _buildConnectPrompt(status),
            ] else ...[
              _buildDateSelectorBar(selectedDate),
              if (status != null && !status.historyAuthorized) ...[
                const SizedBox(height: 10),
                _buildHistoryPermissionBanner(),
              ],
              const SizedBox(height: 14),
              _buildHistoryCard(historyAsync, selectedDate),
              const SizedBox(height: 16),
              snapshotAsync.when(
                data: (snapshot) => snapshot == null
                    ? _buildNoDataForDayCard(selectedDate)
                    : _buildSnapshotSection(snapshot, selectedDate),
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (_, __) => _buildNoDataForDayCard(selectedDate),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildConnectPrompt(HealthSyncStatus? status) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE0E5DC)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Conecta Google Fit',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: _deep,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            status?.statusLabel ??
                'Vincula Salud de Android para consultar pasos, calorías activas, sueño, frecuencia cardíaca e historial de todos tus días.',
            style: const TextStyle(color: Colors.black54, height: 1.4),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _mint,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: _connecting ? null : _connect,
              icon: const Icon(Icons.link_rounded, size: 18),
              label: const Text(
                'Conectar ahora',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoDataForDayCard(DateTime selectedDate) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE0E5DC)),
      ),
      child: Text(
        'No se encontraron registros para ${_formatDateLabel(selectedDate)}.',
        style: const TextStyle(color: Colors.black54, height: 1.4),
      ),
    );
  }

  Widget _buildDateSelectorBar(DateTime selectedDate) {
    final isToday = _isSameDay(selectedDate, _today);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE0E5DC)),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Día anterior',
            onPressed: () =>
                _selectDate(selectedDate.subtract(const Duration(days: 1))),
            icon: const Icon(Icons.chevron_left_rounded, color: _deep),
          ),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _pickDate(selectedDate),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.calendar_today_rounded,
                      size: 15,
                      color: _mint,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        _formatDateLabel(selectedDate),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: _deep,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (!isToday)
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: _mint,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: () => _selectDate(_today),
              child: const Text(
                'Hoy',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
              ),
            ),
          IconButton(
            tooltip: 'Día siguiente',
            onPressed: isToday
                ? null
                : () => _selectDate(selectedDate.add(const Duration(days: 1))),
            icon: Icon(
              Icons.chevron_right_rounded,
              color: isToday ? Colors.grey.shade400 : _deep,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryPermissionBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFE6F3E9),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFC9E2CF)),
      ),
      child: Row(
        children: [
          const Icon(Icons.history_rounded, size: 18, color: _mint),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Activa el historial completo para leer más de 30 días atrás.',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: _deep,
              ),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: _mint,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: const Size(0, 32),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: _requestingHistory ? null : _authorizeFullHistory,
            child: _requestingHistory
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text(
                    'Activar',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                  ),
          ),
        ],
      ),
    );
  }

  double _metricValue(HealthDaySummary day) {
    switch (_historyMetric) {
      case _HealthHistoryMetric.steps:
        return day.steps.toDouble();
      case _HealthHistoryMetric.calories:
        return day.activeCaloriesKcal;
      case _HealthHistoryMetric.sleep:
        return day.sleepHours;
      case _HealthHistoryMetric.distance:
        return day.distanceKm;
    }
  }

  String _formatMetricValue(double value) {
    switch (_historyMetric) {
      case _HealthHistoryMetric.steps:
        return '${value.round()}';
      case _HealthHistoryMetric.calories:
        return '${value.round()} kcal';
      case _HealthHistoryMetric.sleep:
        return '${value.toStringAsFixed(1)} h';
      case _HealthHistoryMetric.distance:
        return '${value.toStringAsFixed(1)} km';
    }
  }

  Color get _historyMetricColor {
    switch (_historyMetric) {
      case _HealthHistoryMetric.steps:
        return _mint;
      case _HealthHistoryMetric.calories:
        return const Color(0xFFD97706);
      case _HealthHistoryMetric.sleep:
        return _accent;
      case _HealthHistoryMetric.distance:
        return const Color(0xFF0284C7);
    }
  }

  Widget _buildHistoryCard(
    AsyncValue<List<HealthDaySummary>> historyAsync,
    DateTime selectedDate,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE0E5DC)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Historial',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: _deep,
                  ),
                ),
              ),
              SegmentedButton<int>(
                showSelectedIcon: false,
                style: ButtonStyle(
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  textStyle: WidgetStateProperty.all(
                    const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                ),
                segments: const [
                  ButtonSegment(value: 7, label: Text('7d')),
                  ButtonSegment(value: 14, label: Text('14d')),
                  ButtonSegment(value: 30, label: Text('30d')),
                ],
                selected: {_historyDays},
                onSelectionChanged: (values) {
                  setState(() => _historyDays = values.first);
                },
              ),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final metric in _HealthHistoryMetric.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(metric.label),
                      selected: _historyMetric == metric,
                      selectedColor: _deep,
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _historyMetric == metric ? Colors.white : _deep,
                      ),
                      onSelected: (_) =>
                          setState(() => _historyMetric = metric),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          historyAsync.when(
            loading: () => const SizedBox(
              height: 120,
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (_, __) => const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Text(
                'No se pudo cargar el historial reciente.',
                style: TextStyle(color: Colors.black54, fontSize: 13),
              ),
            ),
            data: (days) {
              if (days.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Text(
                    'Sin registros históricos en este rango.',
                    style: TextStyle(color: Colors.black54, fontSize: 13),
                  ),
                );
              }
              final values = days.map(_metricValue).toList();
              final maxVal = values.fold<double>(
                0,
                (prev, v) => v > prev ? v : prev,
              );
              final total = values.fold<double>(0, (a, b) => a + b);
              final avg = total / days.length;
              const weekdayLetters = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'Promedio: ${_formatMetricValue(avg)}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: _deep,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        'Toca una barra para ver ese día',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 120,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (int i = 0; i < days.length; i++) ...[
                          Expanded(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => _selectDate(days[i].date),
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: _historyDays >= 30 ? 0.5 : 2,
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Expanded(
                                      child: Align(
                                        alignment: Alignment.bottomCenter,
                                        child: AnimatedContainer(
                                          duration: const Duration(
                                            milliseconds: 220,
                                          ),
                                          curve: Curves.easeOutCubic,
                                          width: _historyDays >= 30
                                              ? 6
                                              : (_historyDays > 7 ? 12 : 20),
                                          height: maxVal <= 0
                                              ? 5
                                              : ((_metricValue(days[i]) /
                                                            maxVal) *
                                                        82)
                                                    .clamp(5.0, 82.0),
                                          decoration: BoxDecoration(
                                            color:
                                                _isSameDay(
                                                  days[i].date,
                                                  selectedDate,
                                                )
                                                ? _historyMetricColor
                                                : _historyMetricColor
                                                      .withValues(alpha: 0.28),
                                            borderRadius: BorderRadius.circular(
                                              999,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      _historyDays >= 30
                                          ? (i % 5 == 0 || i == days.length - 1
                                                ? '${days[i].date.day}'
                                                : '')
                                          : (_historyDays > 7
                                                ? '${days[i].date.day}'
                                                : weekdayLetters[days[i]
                                                          .date
                                                          .weekday -
                                                      1]),
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight:
                                            _isSameDay(
                                              days[i].date,
                                              selectedDate,
                                            )
                                            ? FontWeight.w900
                                            : FontWeight.w600,
                                        color:
                                            _isSameDay(
                                              days[i].date,
                                              selectedDate,
                                            )
                                            ? _deep
                                            : Colors.grey.shade600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSnapshotSection(
    HealthDailySnapshot snapshot,
    DateTime selectedDate,
  ) {
    final isToday = _isSameDay(selectedDate, _today);
    final syncedTime =
        '${snapshot.syncedAt.hour.toString().padLeft(2, '0')}:${snapshot.syncedAt.minute.toString().padLeft(2, '0')}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                isToday
                    ? 'Detalle de hoy'
                    : 'Detalle · ${_formatDateLabel(selectedDate)}',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: _deep,
                ),
              ),
            ),
            Text(
              'Actualizado $syncedTime',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
          ],
        ),
        const SizedBox(height: 10),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 1.65,
          children: [
            _metricTile(
              icon: Icons.directions_walk_rounded,
              color: _mint,
              label: 'Pasos',
              value: '${snapshot.steps}',
              subtitle: '${snapshot.distanceKm.toStringAsFixed(2)} km',
            ),
            _metricTile(
              icon: Icons.local_fire_department_rounded,
              color: const Color(0xFFD97706),
              label: 'Kcal activas',
              value: '${snapshot.activeCaloriesKcal.round()} kcal',
              subtitle: 'Actividad del día',
            ),
            _metricTile(
              icon: Icons.favorite_rounded,
              color: const Color(0xFFDC2626),
              label: 'Frecuencia cardíaca',
              value: snapshot.avgHeartRateBpm != null
                  ? '${snapshot.avgHeartRateBpm!.round()} bpm'
                  : 'Sin lectura',
              subtitle: snapshot.lastHeartRateBpm != null
                  ? 'Última: ${snapshot.lastHeartRateBpm!.round()} bpm'
                  : 'Sin muestras',
            ),
            _metricTile(
              icon: Icons.bedtime_rounded,
              color: _accent,
              label: 'Sueño',
              value: snapshot.sleepHours > 0
                  ? '${snapshot.sleepHours.toStringAsFixed(1)} h'
                  : 'Sin registro',
              subtitle: isToday ? 'Últimas 24 h' : 'Noche del día',
            ),
            _metricTile(
              icon: Icons.water_drop_rounded,
              color: const Color(0xFF0284C7),
              label: 'Hidratación',
              value: '${snapshot.waterLiters.toStringAsFixed(2)} L',
              subtitle: isToday ? 'Registrada hoy' : 'Registrada ese día',
            ),
            _metricTile(
              icon: Icons.monitor_weight_outlined,
              color: _deep,
              label: 'Último peso',
              value: snapshot.latestWeightKg != null
                  ? '${snapshot.latestWeightKg!.toStringAsFixed(1)} kg'
                  : 'Sin registro',
              subtitle: 'Últimos 30 días',
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _addingWater ? null : () => _logWater(0.25),
                icon: const Icon(Icons.water_drop_outlined, size: 17),
                label: const Text('+250 ml agua'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _addingWater ? null : () => _logWater(0.5),
                icon: const Icon(Icons.local_drink_outlined, size: 17),
                label: const Text('+500 ml agua'),
              ),
            ),
          ],
        ),
        if (snapshot.recentWorkouts.isNotEmpty) ...[
          const SizedBox(height: 18),
          const Text(
            'Entrenamientos recientes',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: _deep,
            ),
          ),
          const SizedBox(height: 8),
          for (final w in snapshot.recentWorkouts)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: const Color(0xFFE6F3E9),
                  child: const Icon(Icons.fitness_center, color: _mint),
                ),
                title: Text(
                  w.title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '${w.start.day}/${w.start.month} · ${w.durationMinutes} min'
                  '${w.caloriesBurned != null && w.caloriesBurned! > 0 ? ' · ${w.caloriesBurned!.round()} kcal' : ''}'
                  '${w.sourceName.isNotEmpty ? ' · ${w.sourceName}' : ''}',
                ),
              ),
            ),
        ],
      ],
    );
  }

  Widget _metricTile({
    required IconData icon,
    required Color color,
    required String label,
    required String value,
    required String subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE0E5DC)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Colors.grey.shade700,
                  ),
                ),
              ),
            ],
          ),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w900,
              color: _deep,
            ),
          ),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
          ),
        ],
      ),
    );
  }
}
