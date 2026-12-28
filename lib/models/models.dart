const List<String> kTaskIcons = [
  '📝', '💼', '📚', '🏋️', '🛒', '🧹', '💻', '🎯',
  '⏰', '💰', '❤️', '🎨', '🏠', '📅', '⚡', '🌟',
];

const List<String> kStoreIcons = [
  '🎁', '🎮', '🍕', '☕', '🎬', '🛍️', '🎧', '✈️',
  '📚', '🍦', '🏆', '💎', '🎵', '🛋️', '🍔', '🌟',
];

class AppSettings {
  final String language;
  final String theme;
  final bool notifyEnabled;
  final int notifyIntervalMinutes;
  final int focusMinutes;
  final int shortBreakMinutes;
  final int longBreakMinutes;
  final int focusPoints;
  final int? pointsBalance;

  const AppSettings({
    this.language = 'pt_BR',
    this.theme = 'dark',
    this.notifyEnabled = false,
    this.notifyIntervalMinutes = 60,
    this.focusMinutes = 25,
    this.shortBreakMinutes = 5,
    this.longBreakMinutes = 15,
    this.focusPoints = 5,
    this.pointsBalance,
  });

  AppSettings copyWith({
    String? language,
    String? theme,
    bool? notifyEnabled,
    int? notifyIntervalMinutes,
    int? focusMinutes,
    int? shortBreakMinutes,
    int? longBreakMinutes,
    int? focusPoints,
    int? pointsBalance,
  }) =>
      AppSettings(
        language: language ?? this.language,
        theme: theme ?? this.theme,
        notifyEnabled: notifyEnabled ?? this.notifyEnabled,
        notifyIntervalMinutes: notifyIntervalMinutes ?? this.notifyIntervalMinutes,
        focusMinutes: focusMinutes ?? this.focusMinutes,
        shortBreakMinutes: shortBreakMinutes ?? this.shortBreakMinutes,
        longBreakMinutes: longBreakMinutes ?? this.longBreakMinutes,
        focusPoints: focusPoints ?? this.focusPoints,
        pointsBalance: pointsBalance ?? this.pointsBalance,
      );

  Map<String, dynamic> toJson() => {
        'language': language,
        'theme': theme,
        'notify_enabled': notifyEnabled,
        'notify_interval_minutes': notifyIntervalMinutes,
        'focus_minutes': focusMinutes,
        'short_break_minutes': shortBreakMinutes,
        'long_break_minutes': longBreakMinutes,
        'focus_points': focusPoints,
        if (pointsBalance != null) 'points_balance': pointsBalance,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
        language: (json['language'] ?? 'pt_BR').toString(),
        theme: (json['theme'] ?? 'dark').toString(),
        notifyEnabled: json['notify_enabled'] == true,
        notifyIntervalMinutes: (json['notify_interval_minutes'] as num?)?.toInt() ?? 60,
        focusMinutes: ((json['focus_minutes'] as num?)?.toInt() ?? 25).clamp(1, 180),
        shortBreakMinutes: ((json['short_break_minutes'] as num?)?.toInt() ?? 5).clamp(1, 60),
        longBreakMinutes: ((json['long_break_minutes'] as num?)?.toInt() ?? 15).clamp(1, 90),
        focusPoints: ((json['focus_points'] as num?)?.toInt() ?? 5).clamp(0, 500),
        pointsBalance: (json['points_balance'] as num?)?.toInt(),
      );
}

class TaskItem {
  final String id;
  final String title;
  final String description;
  final String frequency; // daily, weekly, monthly, annual
  final String priority; // low, medium, high
  final String icon;
  final int points;
  final String scheduledDate; // YYYY-MM-DD
  final String scheduledTime; // HH:MM
  final bool latePenaltyEnabled;
  final int latePenaltyPoints;
  final bool expirePenaltyEnabled;
  final int expirePenaltyPoints;
  final String deadlineAt; // YYYY-MM-DDTHH:MM
  final bool isRecurring;
  final bool latePenaltyPending;
  final String category;
  final List<int> weekdays; // 1=Mon .. 7=Sun
  final int streakCount;
  final String lastCompletedAt;
  final String createdAt;

  const TaskItem({
    required this.id,
    required this.title,
    this.description = '',
    this.frequency = 'daily',
    this.priority = 'medium',
    this.icon = '📝',
    this.points = 10,
    this.scheduledDate = '',
    this.scheduledTime = '',
    this.latePenaltyEnabled = false,
    this.latePenaltyPoints = 0,
    this.expirePenaltyEnabled = false,
    this.expirePenaltyPoints = 0,
    this.deadlineAt = '',
    this.isRecurring = false,
    this.latePenaltyPending = false,
    this.category = '',
    this.weekdays = const [],
    this.streakCount = 0,
    this.lastCompletedAt = '',
    this.createdAt = '',
  });

  TaskItem copyWith({
    String? id,
    String? title,
    String? description,
    String? frequency,
    String? priority,
    String? icon,
    int? points,
    String? scheduledDate,
    String? scheduledTime,
    bool? latePenaltyEnabled,
    int? latePenaltyPoints,
    bool? expirePenaltyEnabled,
    int? expirePenaltyPoints,
    String? deadlineAt,
    bool? isRecurring,
    bool? latePenaltyPending,
    String? category,
    List<int>? weekdays,
    int? streakCount,
    String? lastCompletedAt,
    String? createdAt,
  }) =>
      TaskItem(
        id: id ?? this.id,
        title: title ?? this.title,
        description: description ?? this.description,
        frequency: frequency ?? this.frequency,
        priority: priority ?? this.priority,
        icon: icon ?? this.icon,
        points: points ?? this.points,
        scheduledDate: scheduledDate ?? this.scheduledDate,
        scheduledTime: scheduledTime ?? this.scheduledTime,
        latePenaltyEnabled: latePenaltyEnabled ?? this.latePenaltyEnabled,
        latePenaltyPoints: latePenaltyPoints ?? this.latePenaltyPoints,
        expirePenaltyEnabled: expirePenaltyEnabled ?? this.expirePenaltyEnabled,
        expirePenaltyPoints: expirePenaltyPoints ?? this.expirePenaltyPoints,
        deadlineAt: deadlineAt ?? this.deadlineAt,
        isRecurring: isRecurring ?? this.isRecurring,
        latePenaltyPending: latePenaltyPending ?? this.latePenaltyPending,
        category: category ?? this.category,
        weekdays: weekdays ?? this.weekdays,
        streakCount: streakCount ?? this.streakCount,
        lastCompletedAt: lastCompletedAt ?? this.lastCompletedAt,
        createdAt: createdAt ?? this.createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'frequency': frequency,
        'priority': priority,
        'icon': icon,
        'points': points,
        'scheduled_date': scheduledDate,
        'scheduled_time': scheduledTime,
        'late_penalty_enabled': latePenaltyEnabled,
        'late_penalty_points': latePenaltyPoints,
        'expire_penalty_enabled': expirePenaltyEnabled,
        'expire_penalty_points': expirePenaltyPoints,
        'deadline_at': deadlineAt,
        'is_recurring': isRecurring,
        'late_penalty_pending': latePenaltyPending,
        'category': category,
        'weekdays': weekdays,
        'streak_count': streakCount,
        'last_completed_at': lastCompletedAt,
        'created_at': createdAt,
      };

  static List<int> parseWeekdays(dynamic raw) {
    if (raw == null) return const [];
    final list = <int>[];
    if (raw is List) {
      for (final v in raw) {
        final n = int.tryParse(v.toString());
        if (n != null && n >= 1 && n <= 7 && !list.contains(n)) list.add(n);
      }
    } else if (raw is String && raw.trim().isNotEmpty) {
      for (final part in raw.split(',')) {
        final n = int.tryParse(part.trim());
        if (n != null && n >= 1 && n <= 7 && !list.contains(n)) list.add(n);
      }
    }
    list.sort();
    return list;
  }

  factory TaskItem.fromJson(Map<String, dynamic> json, {String? overrideId}) => TaskItem(
        id: overrideId ?? (json['id'] ?? '').toString(),
        title: (json['title'] ?? '').toString(),
        description: (json['description'] ?? '').toString(),
        frequency: (json['frequency'] ?? 'daily').toString(),
        priority: (json['priority'] ?? 'medium').toString(),
        icon: (json['icon'] ?? '📝').toString(),
        points: (json['points'] as num?)?.toInt() ?? 10,
        scheduledDate: (json['scheduled_date'] ?? '').toString(),
        scheduledTime: (json['scheduled_time'] ?? '').toString(),
        latePenaltyEnabled: json['late_penalty_enabled'] == true,
        latePenaltyPoints: (json['late_penalty_points'] as num?)?.toInt() ?? 0,
        expirePenaltyEnabled: json['expire_penalty_enabled'] == true,
        expirePenaltyPoints: (json['expire_penalty_points'] as num?)?.toInt() ?? 0,
        deadlineAt: (json['deadline_at'] ?? '').toString(),
        isRecurring: json['is_recurring'] == true,
        latePenaltyPending: json['late_penalty_pending'] == true,
        category: (json['category'] ?? '').toString(),
        weekdays: parseWeekdays(json['weekdays']),
        streakCount: (json['streak_count'] as num?)?.toInt() ?? 0,
        lastCompletedAt: (json['last_completed_at'] ?? '').toString(),
        createdAt: (json['created_at'] ?? '').toString(),
      );
}

class SubtaskItem {
  final String id;
  final String taskId;
  final String title;
  final String deadlineAt;
  final bool completed;
  final String completedAt;
  final String createdAt;

  const SubtaskItem({
    required this.id,
    required this.taskId,
    required this.title,
    this.deadlineAt = '',
    this.completed = false,
    this.completedAt = '',
    this.createdAt = '',
  });

  SubtaskItem copyWith({
    String? id,
    String? taskId,
    String? title,
    String? deadlineAt,
    bool? completed,
    String? completedAt,
    String? createdAt,
  }) =>
      SubtaskItem(
        id: id ?? this.id,
        taskId: taskId ?? this.taskId,
        title: title ?? this.title,
        deadlineAt: deadlineAt ?? this.deadlineAt,
        completed: completed ?? this.completed,
        completedAt: completedAt ?? this.completedAt,
        createdAt: createdAt ?? this.createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'task_id': taskId,
        'title': title,
        'deadline_at': deadlineAt,
        'completed': completed,
        'completed_at': completedAt,
        'created_at': createdAt,
      };

  factory SubtaskItem.fromJson(Map<String, dynamic> json, {String? overrideId, String? overrideTaskId}) =>
      SubtaskItem(
        id: overrideId ?? (json['id'] ?? '').toString(),
        taskId: overrideTaskId ?? (json['task_id'] ?? '').toString(),
        title: (json['title'] ?? '').toString(),
        deadlineAt: (json['deadline_at'] ?? '').toString(),
        completed: json['completed'] == true,
        completedAt: (json['completed_at'] ?? '').toString(),
        createdAt: (json['created_at'] ?? '').toString(),
      );
}

class TaskCompletionRecord {
  final String id;
  final String taskId;
  final String taskTitle;
  final String taskIcon;
  final String taskPriority;
  final String taskFrequency;
  final bool isRecurring;
  final String periodKey;
  final int pointsAwarded;
  final int penaltyApplied;
  final String completedAt;

  const TaskCompletionRecord({
    required this.id,
    required this.taskId,
    required this.taskTitle,
    this.taskIcon = '📝',
    this.taskPriority = 'medium',
    this.taskFrequency = 'daily',
    this.isRecurring = false,
    required this.periodKey,
    required this.pointsAwarded,
    this.penaltyApplied = 0,
    required this.completedAt,
  });

  TaskCompletionRecord copyWith({String? taskId}) => TaskCompletionRecord(
        id: id,
        taskId: taskId ?? this.taskId,
        taskTitle: taskTitle,
        taskIcon: taskIcon,
        taskPriority: taskPriority,
        taskFrequency: taskFrequency,
        isRecurring: isRecurring,
        periodKey: periodKey,
        pointsAwarded: pointsAwarded,
        penaltyApplied: penaltyApplied,
        completedAt: completedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'task_id': taskId,
        'task_title': taskTitle,
        'task_icon': taskIcon,
        'task_priority': taskPriority,
        'task_frequency': taskFrequency,
        'is_recurring': isRecurring,
        'period_key': periodKey,
        'points_awarded': pointsAwarded,
        'penalty_applied': penaltyApplied,
        'completed_at': completedAt,
      };

  factory TaskCompletionRecord.fromJson(Map<String, dynamic> json, {String? overrideId}) =>
      TaskCompletionRecord(
        id: overrideId ?? (json['id'] ?? '').toString(),
        taskId: (json['task_id'] ?? '').toString(),
        taskTitle: (json['task_title'] ?? '').toString(),
        taskIcon: (json['task_icon'] ?? '📝').toString(),
        taskPriority: (json['task_priority'] ?? 'medium').toString(),
        taskFrequency: (json['task_frequency'] ?? 'daily').toString(),
        isRecurring: json['is_recurring'] == true,
        periodKey: (json['period_key'] ?? '').toString(),
        pointsAwarded: (json['points_awarded'] as num?)?.toInt() ?? 0,
        penaltyApplied: (json['penalty_applied'] as num?)?.toInt() ?? 0,
        completedAt: (json['completed_at'] ?? '').toString(),
      );
}

class TaskExpirationRecord {
  final String id;
  final String taskId;
  final String taskTitle;
  final String taskIcon;
  final String taskPriority;
  final String taskFrequency;
  final String deadlineAt;
  final String periodKey;
  final int pointsDeducted;
  final String appliedAt;

  const TaskExpirationRecord({
    required this.id,
    required this.taskId,
    required this.taskTitle,
    this.taskIcon = '📝',
    this.taskPriority = 'medium',
    this.taskFrequency = 'daily',
    required this.deadlineAt,
    required this.periodKey,
    required this.pointsDeducted,
    required this.appliedAt,
  });

  TaskExpirationRecord copyWith({String? taskId}) => TaskExpirationRecord(
        id: id,
        taskId: taskId ?? this.taskId,
        taskTitle: taskTitle,
        taskIcon: taskIcon,
        taskPriority: taskPriority,
        taskFrequency: taskFrequency,
        deadlineAt: deadlineAt,
        periodKey: periodKey,
        pointsDeducted: pointsDeducted,
        appliedAt: appliedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'task_id': taskId,
        'task_title': taskTitle,
        'task_icon': taskIcon,
        'task_priority': taskPriority,
        'task_frequency': taskFrequency,
        'deadline_at': deadlineAt,
        'period_key': periodKey,
        'points_deducted': pointsDeducted,
        'applied_at': appliedAt,
      };

  factory TaskExpirationRecord.fromJson(Map<String, dynamic> json, {String? overrideId}) =>
      TaskExpirationRecord(
        id: overrideId ?? (json['id'] ?? '').toString(),
        taskId: (json['task_id'] ?? '').toString(),
        taskTitle: (json['task_title'] ?? '').toString(),
        taskIcon: (json['task_icon'] ?? '📝').toString(),
        taskPriority: (json['task_priority'] ?? 'medium').toString(),
        taskFrequency: (json['task_frequency'] ?? 'daily').toString(),
        deadlineAt: (json['deadline_at'] ?? '').toString(),
        periodKey: (json['period_key'] ?? '').toString(),
        pointsDeducted: (json['points_deducted'] as num?)?.toInt() ?? 0,
        appliedAt: (json['applied_at'] ?? '').toString(),
      );
}

class StoreItem {
  final String id;
  final String name;
  final String description;
  final String icon;
  final int costPoints;
  final int maxQuantity; // 0 = unlimited
  final int remainingQuantity;
  final int resetIntervalValue; // 0 = never
  final String resetIntervalUnit; // hours, days, weeks, months
  final String lastResetAt;
  final String nextResetAt;

  const StoreItem({
    required this.id,
    required this.name,
    this.description = '',
    this.icon = '🎁',
    required this.costPoints,
    this.maxQuantity = 0,
    this.remainingQuantity = 0,
    this.resetIntervalValue = 0,
    this.resetIntervalUnit = 'days',
    this.lastResetAt = '',
    this.nextResetAt = '',
  });

  StoreItem copyWith({
    String? id,
    String? name,
    String? description,
    String? icon,
    int? costPoints,
    int? maxQuantity,
    int? remainingQuantity,
    int? resetIntervalValue,
    String? resetIntervalUnit,
    String? lastResetAt,
    String? nextResetAt,
  }) =>
      StoreItem(
        id: id ?? this.id,
        name: name ?? this.name,
        description: description ?? this.description,
        icon: icon ?? this.icon,
        costPoints: costPoints ?? this.costPoints,
        maxQuantity: maxQuantity ?? this.maxQuantity,
        remainingQuantity: remainingQuantity ?? this.remainingQuantity,
        resetIntervalValue: resetIntervalValue ?? this.resetIntervalValue,
        resetIntervalUnit: resetIntervalUnit ?? this.resetIntervalUnit,
        lastResetAt: lastResetAt ?? this.lastResetAt,
        nextResetAt: nextResetAt ?? this.nextResetAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'icon': icon,
        'cost_points': costPoints,
        'max_quantity': maxQuantity,
        'remaining_quantity': remainingQuantity,
        'reset_interval_value': resetIntervalValue,
        'reset_interval_unit': resetIntervalUnit,
        'last_reset_at': lastResetAt,
        'next_reset_at': nextResetAt,
      };

  factory StoreItem.fromJson(Map<String, dynamic> json, {String? overrideId}) => StoreItem(
        id: overrideId ?? (json['id'] ?? '').toString(),
        name: (json['name'] ?? '').toString(),
        description: (json['description'] ?? '').toString(),
        icon: (json['icon'] ?? '🎁').toString(),
        costPoints: (json['cost_points'] as num?)?.toInt() ?? 10,
        maxQuantity: (json['max_quantity'] as num?)?.toInt() ?? 0,
        remainingQuantity: (json['remaining_quantity'] as num?)?.toInt() ?? 0,
        resetIntervalValue: (json['reset_interval_value'] as num?)?.toInt() ?? 0,
        resetIntervalUnit: (json['reset_interval_unit'] ?? 'days').toString(),
        lastResetAt: (json['last_reset_at'] ?? '').toString(),
        nextResetAt: (json['next_reset_at'] ?? '').toString(),
      );
}

class PurchaseRecord {
  final String id;
  final String itemId;
  final String itemName;
  final int costPoints;
  final String purchasedAt;

  const PurchaseRecord({
    required this.id,
    this.itemId = '',
    required this.itemName,
    required this.costPoints,
    required this.purchasedAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'item_id': itemId,
        'item_name': itemName,
        'cost_points': costPoints,
        'purchased_at': purchasedAt,
      };

  factory PurchaseRecord.fromJson(Map<String, dynamic> json, {String? overrideId}) =>
      PurchaseRecord(
        id: overrideId ?? (json['id'] ?? '').toString(),
        itemId: (json['item_id'] ?? '').toString(),
        itemName: (json['item_name'] ?? '').toString(),
        costPoints: (json['cost_points'] as num?)?.toInt() ?? 0,
        purchasedAt: (json['purchased_at'] ?? '').toString(),
      );
}

class FocusSessionRecord {
  final String id;
  final String? taskId;
  final String taskTitle;
  final int durationMinutes;
  final int pointsAwarded;
  final String completedAt;

  const FocusSessionRecord({
    required this.id,
    this.taskId,
    this.taskTitle = '',
    required this.durationMinutes,
    required this.pointsAwarded,
    required this.completedAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'task_id': taskId,
        'task_title': taskTitle,
        'duration_minutes': durationMinutes,
        'points_awarded': pointsAwarded,
        'completed_at': completedAt,
      };

  factory FocusSessionRecord.fromJson(Map<String, dynamic> json, {String? overrideId}) =>
      FocusSessionRecord(
        id: overrideId ?? (json['id'] ?? '').toString(),
        taskId: json['task_id']?.toString(),
        taskTitle: (json['task_title'] ?? '').toString(),
        durationMinutes: (json['duration_minutes'] as num?)?.toInt() ?? 25,
        pointsAwarded: (json['points_awarded'] as num?)?.toInt() ?? 0,
        completedAt: (json['completed_at'] ?? '').toString(),
      );
}

class DashboardStats {
  final int totalActiveTasks;
  final int completedCount;
  final int expiredCount;
  final double completionRate;
  final int pointsBalance;
  final int pointsEarned;
  final int pointsPenalized;
  final int pointsSpent;
  final int focusSessionsCount;
  final int focusMinutesTotal;
  final Map<String, int> byFrequency;
  final Map<String, int> byCategory;

  const DashboardStats({
    required this.totalActiveTasks,
    required this.completedCount,
    required this.expiredCount,
    required this.completionRate,
    required this.pointsBalance,
    required this.pointsEarned,
    required this.pointsPenalized,
    required this.pointsSpent,
    required this.focusSessionsCount,
    required this.focusMinutesTotal,
    required this.byFrequency,
    required this.byCategory,
  });
}
