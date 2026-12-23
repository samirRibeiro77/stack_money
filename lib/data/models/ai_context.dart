import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:stack_money/data/helper/export_key.dart';
import 'package:stack_money/data/models/bucket.dart';
import 'package:stack_money/data/models/history.dart';
import 'package:stack_money/data/models/salary_plan.dart';

class AiContext {
  final String userName;
  final SalaryPlan? currentPlan;
  final List<Bucket> buckets;
  final List<History> history;

  AiContext({
    required this.userName,
    required this.buckets,
    required this.history,
    this.currentPlan,
  });

  Map<String, Object?> get toMap => {
    if (currentPlan != null) ExportKey.currentPlan: currentPlan!.toJson(),
    ExportKey.latestHistory: history.map((h) => h.toJson()).toList(),
    ExportKey.buckets: buckets.map((b) => b.toJson()).toList(),
    ExportKey.userName: userName,
    ExportKey.currentTimestamp: Timestamp.now()
  };

  String get json => jsonEncode(
    toMap,
    toEncodable: (nonEncodable) {
      if (nonEncodable is Timestamp) {
        return nonEncodable.toDate().toIso8601String();
      }
      return nonEncodable.toString();
    },
  );
}
