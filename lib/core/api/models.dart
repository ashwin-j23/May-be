import 'package:soundbridge/shared/models/unified.dart';

class AppToken {
  final String token;
  final User user;

  const AppToken({required this.token, required this.user});

  factory AppToken.fromJson(Map<String, dynamic> json) => AppToken(
        token: json['token'] as String,
        user: User.fromJson(json['user'] as Map<String, dynamic>),
      );

  Map<String, dynamic> toJson() => {
        'token': token,
        'user': user.toJson(),
      };
}

class User {
  final String id;
  final String username;
  final SupporterInfo? supporter;

  const User({
    required this.id,
    required this.username,
    this.supporter,
  });

  factory User.fromJson(Map<String, dynamic> json) => User(
        id: json['id'] as String,
        username: json['username'] as String,
        supporter: json['supporter'] != null
            ? SupporterInfo.fromJson(json['supporter'] as Map<String, dynamic>)
            : null,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'username': username,
        'supporter': supporter?.toJson(),
      };
}

class SupporterInfo {
  final String tier;
  final bool active;
  final List<String> benefits;
  final String? expiresAt;

  const SupporterInfo({
    required this.tier,
    required this.active,
    required this.benefits,
    this.expiresAt,
  });

  factory SupporterInfo.fromJson(Map<String, dynamic> json) => SupporterInfo(
        tier: json['tier'] as String,
        active: json['active'] as bool,
        benefits: (json['benefits'] as List<dynamic>)
            .map((e) => e as String)
            .toList(),
        expiresAt: json['expiresAt'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'tier': tier,
        'active': active,
        'benefits': benefits,
        'expiresAt': expiresAt,
      };
}

class SupporterStatus {
  final String tier;
  final bool active;
  final List<String> benefits;
  final String? expiresAt;

  const SupporterStatus({
    required this.tier,
    required this.active,
    required this.benefits,
    this.expiresAt,
  });

  factory SupporterStatus.fromJson(Map<String, dynamic> json) => SupporterStatus(
        tier: json['tier'] as String,
        active: json['active'] as bool,
        benefits: (json['benefits'] as List<dynamic>)
            .map((e) => e as String)
            .toList(),
        expiresAt: json['expiresAt'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'tier': tier,
        'active': active,
        'benefits': benefits,
        'expiresAt': expiresAt,
      };
}

class SupporterTier {
  final String id;
  final String name;
  final int priceCents;
  final String? interval;
  final List<String> benefits;

  const SupporterTier({
    required this.id,
    required this.name,
    required this.priceCents,
    this.interval,
    required this.benefits,
  });

  factory SupporterTier.fromJson(Map<String, dynamic> json) => SupporterTier(
        id: json['id'] as String,
        name: json['name'] as String,
        priceCents: json['price'] as int,
        interval: json['interval'] as String?,
        benefits: (json['benefits'] as List<dynamic>)
            .map((e) => e as String)
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'price': priceCents,
        'interval': interval,
        'benefits': benefits,
      };
}

class CheckoutSession {
  final String checkoutUrl;
  final String sessionId;

  const CheckoutSession({required this.checkoutUrl, required this.sessionId});

  factory CheckoutSession.fromJson(Map<String, dynamic> json) => CheckoutSession(
        checkoutUrl: json['checkoutUrl'] as String,
        sessionId: json['sessionId'] as String,
      );

  Map<String, dynamic> toJson() => {
        'checkoutUrl': checkoutUrl,
        'sessionId': sessionId,
      };
}

class AnalyticsEventPayload {
  final String eventName;
  final Map<String, dynamic>? properties;
  final String? userId;
  final String? sessionId;

  const AnalyticsEventPayload({
    required this.eventName,
    this.properties,
    this.userId,
    this.sessionId,
  });

  Map<String, dynamic> toJson() => {
        'eventName': eventName,
        if (properties != null) 'properties': properties,
        if (userId != null) 'userId': userId,
        if (sessionId != null) 'sessionId': sessionId,
      };
}

class BatchEventPayload {
  final String eventName;
  final Map<String, dynamic>? properties;
  final String? userId;
  final String? sessionId;
  final int? timestamp;

  const BatchEventPayload({
    required this.eventName,
    this.properties,
    this.userId,
    this.sessionId,
    this.timestamp,
  });

  Map<String, dynamic> toJson() => {
        'eventName': eventName,
        if (properties != null) 'properties': properties,
        if (userId != null) 'userId': userId,
        if (sessionId != null) 'sessionId': sessionId,
        if (timestamp != null) 'timestamp': timestamp,
      };
}

class AnalyticsSummary {
  final int totalEvents;
  final int dailyEvents;
  final int weeklyEvents;
  final int monthlyEvents;
  final List<TopEvent> topEvents;
  final int dailyActiveUsers;

  const AnalyticsSummary({
    required this.totalEvents,
    required this.dailyEvents,
    required this.weeklyEvents,
    required this.monthlyEvents,
    required this.topEvents,
    required this.dailyActiveUsers,
  });

  factory AnalyticsSummary.fromJson(Map<String, dynamic> json) =>
      AnalyticsSummary(
        totalEvents: json['totalEvents'] as int,
        dailyEvents: json['dailyEvents'] as int,
        weeklyEvents: json['weeklyEvents'] as int,
        monthlyEvents: json['monthlyEvents'] as int,
        topEvents: (json['topEvents'] as List<dynamic>)
            .map((e) => TopEvent.fromJson(e as Map<String, dynamic>))
            .toList(),
        dailyActiveUsers: json['dailyActiveUsers'] as int,
      );

  Map<String, dynamic> toJson() => {
        'totalEvents': totalEvents,
        'dailyEvents': dailyEvents,
        'weeklyEvents': weeklyEvents,
        'monthlyEvents': monthlyEvents,
        'topEvents': topEvents.map((e) => e.toJson()).toList(),
        'dailyActiveUsers': dailyActiveUsers,
      };
}

class TopEvent {
  final String event;
  final int count;

  const TopEvent({required this.event, required this.count});

  factory TopEvent.fromJson(Map<String, dynamic> json) => TopEvent(
        event: json['event'] as String,
        count: json['count'] as int,
      );

  Map<String, dynamic> toJson() => {
        'event': event,
        'count': count,
      };
}
